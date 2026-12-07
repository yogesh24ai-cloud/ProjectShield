import tempfile
import unittest
from datetime import date, timedelta
from pathlib import Path

from backend import database
from backend.app import app


class ProjectMonitoringApiTest(unittest.TestCase):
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
            ("other", "Other Member")
        ):
            email = f"{role}@example.test"
            password = "secure-test-password"
            response = self.client.post(
                "/auth/register",
                json={
                    "full_name": full_name,
                    "email": email,
                    "password": password
                }
            )
            self.assertEqual(response.status_code, 201)
            self.user_ids[role] = response.get_json()["user"]["id"]

            response = self.client.post(
                "/auth/login",
                json={"email": email, "password": password}
            )
            self.assertEqual(response.status_code, 200)
            self.tokens[role] = response.get_json()["token"]

        response = self.client.post(
            "/projects",
            headers=self._headers("leader"),
            json={"name": "Monitoring API project"}
        )
        self.assertEqual(response.status_code, 201)
        self.project_id = response.get_json()["project"]["id"]

        for role in ("member", "other"):
            response = self.client.post(
                f"/projects/{self.project_id}/members",
                headers=self._headers("leader"),
                json={"email": f"{role}@example.test"}
            )
            self.assertEqual(response.status_code, 201)

    def tearDown(self):
        self.temporary_directory.cleanup()
        database.DATABASE_DIR = self.previous_database_dir
        database.DATABASE_PATH = self.previous_database_path

    def _headers(self, role):
        return {"Authorization": f"Bearer {self.tokens[role]}"}

    def test_task_permissions_progress_overdue_and_notifications(self):
        yesterday = (date.today() - timedelta(days=1)).isoformat()
        start_date = (date.today() - timedelta(days=7)).isoformat()
        response = self.client.post(
            f"/projects/{self.project_id}/tasks",
            headers=self._headers("leader"),
            json={
                "title": "Build monitoring screen",
                "description": "Deliver the first monitoring view",
                "assigned_to": self.user_ids["member"],
                "priority": "high",
                "start_date": start_date,
                "due_date": yesterday
            }
        )
        self.assertEqual(response.status_code, 201)
        task = response.get_json()["task"]
        self.assertEqual(task["start_date"], start_date)

        response = self.client.get(
            f"/projects/{self.project_id}/tasks",
            headers=self._headers("member")
        )
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.get_json()["tasks"][0]["id"], task["id"])

        response = self.client.put(
            f"/tasks/{task['id']}",
            headers=self._headers("member"),
            json={"progress": 35}
        )
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.get_json()["task"]["status"], "in_progress")
        self.assertEqual(response.get_json()["task"]["progress"], 35)

        response = self.client.put(
            f"/tasks/{task['id']}",
            headers=self._headers("other"),
            json={"progress": 80}
        )
        self.assertEqual(response.status_code, 403)

        response = self.client.put(
            f"/tasks/{task['id']}",
            headers=self._headers("member"),
            json={"title": "Unauthorized title change"}
        )
        self.assertEqual(response.status_code, 403)

        dashboard_url = (
            f"/projects/{self.project_id}/monitoring/dashboard"
        )
        first_dashboard = self.client.get(
            dashboard_url,
            headers=self._headers("leader")
        )
        second_dashboard = self.client.get(
            dashboard_url,
            headers=self._headers("leader")
        )
        self.assertEqual(first_dashboard.status_code, 200)
        self.assertEqual(second_dashboard.status_code, 200)
        dashboard = first_dashboard.get_json()["dashboard"]
        self.assertEqual(dashboard["progress_percentage"], 35.0)
        self.assertTrue(
            dashboard["progress_rule"].startswith("Arithmetic mean of")
        )
        self.assertEqual(dashboard["task_counts"]["overdue"], 1)
        self.assertEqual(len(dashboard["insights"]), 2)

        response = self.client.put(
            f"/tasks/{task['id']}",
            headers=self._headers("member"),
            json={"status": "completed"}
        )
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.get_json()["task"]["progress"], 100)

        for role, expected_types in (
            ("leader", {
                "task_progress",
                "task_completed",
                "task_overdue"
            }),
            ("member", {
                "project_invitation",
                "task_assigned",
                "task_overdue"
            }),
            ("other", {"project_invitation"})
        ):
            response = self.client.get(
                "/notifications",
                headers=self._headers(role)
            )
            self.assertEqual(response.status_code, 200)
            project_notifications = [
                notification["notification_type"]
                for notification in response.get_json()["notifications"]
                if notification["project_id"] == self.project_id
            ]
            types = set(project_notifications)
            self.assertEqual(types, expected_types)
            self.assertEqual(
                project_notifications.count("task_overdue"),
                1 if role in ("leader", "member") else 0
            )

    def test_project_updates_persist_and_notify_leader(self):
        updates = [
            {
                "completion_percentage": 20,
                "work_completed": "Initial design",
                "work_in_progress": "API integration",
                "blockers": "Waiting for access",
                "resource_issues": "No spare test device",
                "delay_information": "One day delay",
                "remarks": "First update"
            },
            {
                "completion_percentage": 30,
                "work_completed": "API integration",
                "remarks": "Second update"
            }
        ]

        saved = []
        for update_data in updates:
            response = self.client.post(
                f"/projects/{self.project_id}/monitoring",
                headers=self._headers("member"),
                json=update_data
            )
            self.assertEqual(response.status_code, 201)
            saved.append(response.get_json()["monitoring"])

        database.init_db()

        response = self.client.get(
            f"/projects/{self.project_id}/monitoring",
            headers=self._headers("leader")
        )
        self.assertEqual(response.status_code, 200)
        history = response.get_json()["monitoring_history"]
        self.assertEqual(
            [item["id"] for item in history],
            [item["id"] for item in saved]
        )
        self.assertEqual(history[0]["work_completed"], "Initial design")
        self.assertEqual(history[0]["blockers"], "Waiting for access")
        self.assertEqual(history[1]["remarks"], "Second update")

        response = self.client.get(
            "/notifications",
            headers=self._headers("leader")
        )
        received_updates = [
            notification for notification in response.get_json()["notifications"]
            if (
                notification["project_id"] == self.project_id
                and notification["notification_type"] == "monitoring_updated"
            )
        ]
        self.assertEqual(len(received_updates), 2)

        for role in ("member", "other"):
            response = self.client.get(
                "/notifications",
                headers=self._headers(role)
            )
            notifications = response.get_json()["notifications"]
            self.assertFalse(any(
                notification["notification_type"] == "monitoring_updated"
                and notification["project_id"] == self.project_id
                for notification in notifications
            ))

    def test_existing_profile_questionnaire_and_prediction_api(self):
        for endpoint in (
            f"/projects/{self.project_id}/profile",
            f"/projects/{self.project_id}/questionnaire"
        ):
            response = self.client.get(
                endpoint,
                headers=self._headers("leader")
            )
            self.assertEqual(response.status_code, 200)
            self.assertEqual(response.get_json()["status"], "success")

        project_features = {
            "project_type": "Software Development",
            "industry": "IT",
            "methodology": "Agile",
            "complexity": "High",
            "priority": "High",
            "team_size": 5,
            "team_avg_experience_years": 1,
            "planned_budget_uah": 50000,
            "planned_duration_months": 6,
            "planned_effort_hours": 1000,
            "resource_utilization_pct": 90,
            "requirements_volatility_pct": 40,
            "dependency_count": 8,
            "vendor_count": 2,
            "risk_register_count": 3,
            "risk_mitigation_maturity_1_5": 2,
            "stakeholder_engagement_1_5": 2,
            "expected_change_requests": 10,
            "expected_team_turnover_pct": 25,
            "legacy_integration_required": 1,
            "data_quality_maturity_1_5": 2,
            "security_requirements_level_1_5": 4,
            "governance_maturity_1_5": 2
        }
        response = self.client.post("/predict", json=project_features)
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.get_json()["status"], "success")
        self.assertIn("predicted_risk", response.get_json()["result"])

        response = self.client.post(
            "/predict",
            json={"project_type": "Software Development"}
        )
        self.assertEqual(response.status_code, 400)
        self.assertTrue(response.get_json()["missing_features"])

        invalid_features = dict(project_features)
        invalid_features["team_size"] = True
        response = self.client.post("/predict", json=invalid_features)
        self.assertEqual(response.status_code, 400)
        self.assertEqual(
            response.get_json()["invalid_features"],
            ["team_size"]
        )


if __name__ == "__main__":
    unittest.main()
