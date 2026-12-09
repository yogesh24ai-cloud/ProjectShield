import tempfile
import unittest
from pathlib import Path

from backend import database
from backend.app import app


class PersonalUserProfileApiTest(unittest.TestCase):
    def setUp(self):
        self.previous_database_dir = database.DATABASE_DIR
        self.previous_database_path = database.DATABASE_PATH
        self.temporary_directory = tempfile.TemporaryDirectory()
        database.DATABASE_DIR = Path(self.temporary_directory.name)
        database.DATABASE_PATH = Path(self.temporary_directory.name) / "projectshield.db"
        database.init_db()
        app.config["TESTING"] = True
        self.client = app.test_client()

        response = self.client.post("/auth/register", json={
            "full_name": "Test Student",
            "email": "student@example.test",
            "password": "secure-test-password",
        })
        self.assertEqual(response.status_code, 201)
        response = self.client.post("/auth/login", json={
            "email": "student@example.test",
            "password": "secure-test-password",
        })
        self.assertEqual(response.status_code, 200)
        self.headers = {"Authorization": f"Bearer {response.get_json()['token']}"}

    def tearDown(self):
        self.temporary_directory.cleanup()
        database.DATABASE_DIR = self.previous_database_dir
        database.DATABASE_PATH = self.previous_database_path

    def test_profile_starts_incomplete_and_saves_all_fields(self):
        response = self.client.get("/auth/profile", headers=self.headers)
        self.assertEqual(response.status_code, 200)
        self.assertFalse(response.get_json()["profile"]["profile_completed"])

        response = self.client.put("/auth/profile", headers=self.headers, json={
            "course": "CSE (AI&ML)",
            "study_year": "3rd year",
            "college": "DR TTIT KGF",
            "has_project_experience": True,
            "skills": ["Python", "Java", "Machine Learning"],
            "preferred_project_role": "Team member",
        })
        self.assertEqual(response.status_code, 200)
        saved = response.get_json()["profile"]
        self.assertTrue(saved["profile_completed"])
        self.assertEqual(saved["course"], "CSE (AI&ML)")
        self.assertEqual(saved["study_year"], "3rd year")
        self.assertEqual(saved["college"], "DR TTIT KGF")
        self.assertTrue(saved["has_project_experience"])
        self.assertEqual(saved["skills"], ["Python", "Java", "Machine Learning"])
        self.assertEqual(saved["preferred_project_role"], "Team member")

        response = self.client.get("/auth/profile", headers=self.headers)
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.get_json()["profile"], saved)

    def test_invalid_profile_values_are_rejected(self):
        response = self.client.put("/auth/profile", headers=self.headers, json={
            "course": "Not a real course",
            "study_year": "3rd year",
            "college": "Example College",
            "has_project_experience": False,
            "skills": [],
            "preferred_project_role": "Leader",
        })
        self.assertEqual(response.status_code, 400)

    def test_profile_requires_authentication(self):
        self.assertEqual(self.client.get("/auth/profile").status_code, 401)


if __name__ == "__main__":
    unittest.main()
