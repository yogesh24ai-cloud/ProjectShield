import tempfile
import unittest
from datetime import date, timedelta
from pathlib import Path

from backend import database
from backend.app import app


class CompletionEvaluationApiTest(unittest.TestCase):
    def setUp(self):
        self.previous_database_dir = database.DATABASE_DIR
        self.previous_database_path = database.DATABASE_PATH
        self.temporary_directory = tempfile.TemporaryDirectory()
        database.DATABASE_DIR = Path(self.temporary_directory.name)
        database.DATABASE_PATH = (
            Path(self.temporary_directory.name) / "projectshield.db"
        )
        database.init_db()

        app.config["TESTING"] = True
        self.client = app.test_client()
        self.tokens = {}
        self.user_ids = {}

        for role, full_name in (
            ("leader", "Project Leader"),
            ("member", "Assigned Member"),
            ("outsider", "Outside User"),
        ):
            email = f"{role}@example.test"
            response = self.client.post(
                "/auth/register",
                json={
                    "full_name": full_name,
                    "email": email,
                    "password": "secure-test-password",
                },
            )
            self.assertEqual(response.status_code, 201)
            self.user_ids[role] = response.get_json()["user"]["id"]

            response = self.client.post(
                "/auth/login",
                json={
                    "email": email,
                    "password": "secure-test-password",
                },
            )
            self.assertEqual(response.status_code, 200)
            self.tokens[role] = response.get_json()["token"]

        response = self.client.post(
            "/projects",
            headers=self._headers("leader"),
            json={"name": "Completion API project", "objectives": "Deliver a tested app"},
        )
        self.assertEqual(response.status_code, 201)
        self.project_id = response.get_json()["project"]["id"]

        response = self.client.post(
            f"/projects/{self.project_id}/members",
            headers=self._headers("leader"),
            json={"email": "member@example.test"},
        )
        self.assertEqual(response.status_code, 201)

    def tearDown(self):
        self.temporary_directory.cleanup()
        database.DATABASE_DIR = self.previous_database_dir
        database.DATABASE_PATH = self.previous_database_path

    def _headers(self, role):
        return {"Authorization": f"Bearer {self.tokens[role]}"}

    def _request_completion(self):
        return self.client.post(
            f"/projects/{self.project_id}/completion-requests",
            headers=self._headers("member"),
            json={"request_note": "All agreed deliverables are ready."},
        )

    def _project_status(self):
        connection = database.get_connection()
        try:
            row = connection.execute(
                "SELECT status FROM projects WHERE id = ?",
                (self.project_id,),
            ).fetchone()
            return row["status"]
        finally:
            connection.close()

    def test_request_duplicate_notification_and_permissions(self):
        response = self._request_completion()
        self.assertEqual(response.status_code, 201)
        request_id = response.get_json()["request_id"]

        self.assertEqual(self._project_status(), "active")
        response = self._request_completion()
        self.assertEqual(response.status_code, 409)

        for role in ("member", "outsider"):
            response = self.client.post(
                f"/projects/{self.project_id}/completion-requests/"
                f"{request_id}/approve",
                headers=self._headers(role),
                json={"objectives_score": 80},
            )
            self.assertEqual(response.status_code, 403)

        response = self.client.get(
            "/notifications",
            headers=self._headers("leader"),
        )
        self.assertEqual(response.status_code, 200)
        self.assertTrue(any(
            item["notification_type"] == "completion_requested"
            and item["project_id"] == self.project_id
            for item in response.get_json()["notifications"]
        ))
        self.assertEqual(self._project_status(), "active")

    def test_rejection_persists_reason_and_leaves_project_active(self):
        request_id = self._request_completion().get_json()["request_id"]

        response = self.client.post(
            f"/projects/{self.project_id}/completion-requests/"
            f"{request_id}/reject",
            headers=self._headers("leader"),
            json={"review_note": "Please finish the final test pass."},
        )
        self.assertEqual(response.status_code, 200)
        self.assertEqual(self._project_status(), "active")

        response = self.client.get(
            f"/projects/{self.project_id}/completion-requests",
            headers=self._headers("member"),
        )
        self.assertEqual(response.status_code, 200)
        completion_requests = (
            response.get_json().get("requests")
            or response.get_json()["completion_requests"]
        )
        self.assertEqual(completion_requests[0]["status"], "rejected")
        self.assertEqual(
            completion_requests[0]["review_note"],
            "Please finish the final test pass.",
        )

        response = self.client.get(
            "/notifications",
            headers=self._headers("member"),
        )
        self.assertTrue(any(
            item["notification_type"] == "completion_rejected"
            and item["project_id"] == self.project_id
            for item in response.get_json()["notifications"]
        ))

    def test_approval_persists_weighted_report_once(self):
        tomorrow = (date.today() + timedelta(days=1)).isoformat()
        connection = database.get_connection()
        try:
            connection.execute(
                """
                INSERT INTO tasks (
                    project_id, title, assigned_to, created_by, status,
                    priority, progress, due_date, complexity, quality_score,
                    quality_reviewed_by, completed_at
                )
                VALUES (?, ?, ?, ?, 'completed', 'high', 100, ?, 3, 4,
                        ?, CURRENT_TIMESTAMP)
                """,
                (
                    self.project_id,
                    "Deliver tested mobile app",
                    self.user_ids["member"],
                    self.user_ids["leader"],
                    tomorrow,
                    self.user_ids["leader"],
                ),
            )
            connection.execute(
                """
                INSERT INTO project_updates (
                    project_id, created_by, quality_score, remarks
                )
                VALUES (?, ?, 4, 'Final quality review')
                """,
                (self.project_id, self.user_ids["leader"]),
            )
            connection.commit()
        finally:
            connection.close()

        request_id = self._request_completion().get_json()["request_id"]
        response = self.client.post(
            f"/projects/{self.project_id}/completion-requests/"
            f"{request_id}/approve",
            headers=self._headers("leader"),
            json={
                "objectives_score": 80,
                "planning_score": 60,
                "collaboration_score": 70,
                "notes": "Release completed.",
            },
        )
        self.assertEqual(response.status_code, 201)
        result = response.get_json()
        report_id = result["report_id"]
        report = result["report"]
        evaluation = report["overall_evaluation"]

        self.assertEqual(self._project_status(), "completed")
        self.assertEqual(evaluation["components"]["execution_score"], 95)
        self.assertEqual(evaluation["components"]["final_quality_score"], 80)
        self.assertEqual(evaluation["overall_score"], 82)
        self.assertEqual(evaluation["data_completeness"], 100)
        self.assertFalse(evaluation["provisional"])
        self.assertIn(
            "fixed weighted sum",
            evaluation["explanations"]["overall_score"].lower(),
        )
        self.assertEqual(report["team_execution"]["execution_score"], 95)
        member_score = next(
            item for item in report["individual_contributions"]
            if item["user_id"] == self.user_ids["member"]
        )
        self.assertEqual(member_score["execution_score"], 95)
        self.assertEqual(report["task_summary"]["completed"], 1)
        self.assertEqual(
            report["important_achievements"][0]["title"],
            "Deliver tested mobile app",
        )
        self.assertEqual(report["risk_and_monitoring"]["monitoring_update_count"], 1)

        duplicate = self.client.post(
            f"/projects/{self.project_id}/completion-requests/"
            f"{request_id}/approve",
            headers=self._headers("leader"),
            json={},
        )
        self.assertEqual(duplicate.status_code, 409)

        connection = database.get_connection()
        try:
            count = connection.execute(
                "SELECT COUNT(*) AS count FROM achievement_reports WHERE project_id = ?",
                (self.project_id,),
            ).fetchone()["count"]
        finally:
            connection.close()
        self.assertEqual(count, 1)

        saved_report = self.client.get(
            f"/projects/{self.project_id}/achievement-report",
            headers=self._headers("member"),
        )
        self.assertEqual(saved_report.status_code, 200)
        self.assertEqual(saved_report.get_json()["report"]["id"], report_id)

        notification_response = self.client.get(
            "/notifications",
            headers=self._headers("member"),
        )
        self.assertTrue(any(
            item["notification_type"] == "project_completed"
            and item["project_id"] == self.project_id
            for item in notification_response.get_json()["notifications"]
        ))

    def test_partial_overall_score_uses_fixed_weights_and_is_provisional(self):
        response = self.client.post(
            f"/projects/{self.project_id}/evaluation/calculate",
            headers=self._headers("leader"),
            json={"objectives_score": 80},
        )
        self.assertEqual(response.status_code, 200)
        score = response.get_json()["evaluation"]["project_score"]
        self.assertEqual(score["overall_score"], 12)
        self.assertEqual(score["data_completeness"], 15)
        self.assertTrue(score["provisional"])
        self.assertIsNone(score["components"]["execution_score"])

        response = self.client.post(
            f"/projects/{self.project_id}/evaluation/calculate",
            headers=self._headers("member"),
            json={"objectives_score": 80},
        )
        self.assertEqual(response.status_code, 403)

        response = self.client.get(
            f"/projects/{self.project_id}/evaluation",
            headers=self._headers("member"),
        )
        self.assertEqual(response.status_code, 200)
        saved_score = response.get_json()["evaluation"]["project_score"]
        self.assertEqual(saved_score["overall_score"], 12)
        self.assertEqual(saved_score["components"], score["components"])
        self.assertEqual(saved_score["weights"], score["weights"])

    def test_legacy_review_cannot_complete_without_a_report(self):
        request_id = self._request_completion().get_json()["request_id"]

        response = self.client.put(
            f"/completion-requests/{request_id}/review",
            headers=self._headers("leader"),
            json={"decision": "approved"},
        )
        self.assertEqual(response.status_code, 409)
        self.assertEqual(self._project_status(), "active")


if __name__ == "__main__":
    unittest.main()
