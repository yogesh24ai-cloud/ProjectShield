import unittest

from backend.profile_routes import build_questions


class AdaptiveQuestionnaireTest(unittest.TestCase):
    def test_questionnaire_has_sixteen_stable_required_questions(self):
        _, questions = build_questions(
            {"idea": "Student project", "project_type": "Software"},
            {},
        )

        self.assertEqual(len(questions), 16)
        self.assertEqual(
            [question["id"] for question in questions],
            [
                "project_name",
                "project_kind",
                "project_about",
                "project_goal",
                "team_size",
                "planned_duration",
                "steps_planned",
                "resources_available",
                "team_roles_clear",
                "completion_confidence",
                "technical_difficulties",
                "external_dependencies",
                "requirements_change",
                "team_time",
                "team_communication",
                "tasks_on_time",
            ],
        )
        self.assertTrue(all(question["required"] for question in questions))

    def test_hardware_resources_and_difficulties_are_adapted(self):
        _, questions = build_questions(
            {"idea": "Smart sensor prototype", "project_type": "Hardware"},
            {},
        )

        by_id = {question["id"]: question for question in questions}
        self.assertIn("components", by_id["resources_available"]["text"].lower())
        self.assertIn("hardware", by_id["technical_difficulties"]["text"].lower())

    def test_research_resources_and_difficulties_are_adapted(self):
        _, questions = build_questions(
            {"idea": "A research study", "project_type": "Research"},
            {},
        )

        by_id = {question["id"]: question for question in questions}
        self.assertIn("information", by_id["resources_available"]["text"].lower())
        self.assertIn("research", by_id["technical_difficulties"]["text"].lower())

    def test_software_questions_use_beginner_friendly_wording(self):
        _, questions = build_questions(
            {"idea": "A student mobile application", "project_type": "Software"},
            {},
        )

        by_id = {question["id"]: question for question in questions}
        self.assertIn("software", by_id["resources_available"]["text"].lower())
        self.assertIn("programming", by_id["technical_difficulties"]["text"].lower())


if __name__ == "__main__":
    unittest.main()
