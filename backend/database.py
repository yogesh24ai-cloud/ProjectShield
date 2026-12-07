
import sqlite3
from pathlib import Path

# ---------------------------------------------------------
# PROJECT PATHS
# ---------------------------------------------------------

BASE_DIR = Path(__file__).resolve().parent.parent

DATABASE_DIR = BASE_DIR / "instance"
DATABASE_PATH = DATABASE_DIR / "projectshield.db"


def get_connection():
    """Create a connection to the ProjectShield database."""

    DATABASE_DIR.mkdir(parents=True, exist_ok=True)

    connection = sqlite3.connect(
        DATABASE_PATH,
        timeout=30
    )

    connection.row_factory = sqlite3.Row
    connection.execute("PRAGMA foreign_keys = ON")
    connection.execute("PRAGMA busy_timeout = 30000")

    return connection


def add_column_if_missing(connection, table_name, column_definition):
    """Safely add a column to an existing table."""

    column_name = column_definition.split()[0]

    existing_columns = [
        row["name"]
        for row in connection.execute(
            f"PRAGMA table_info({table_name})"
        ).fetchall()
    ]

    if column_name not in existing_columns:
        connection.execute(
            f"ALTER TABLE {table_name} ADD COLUMN {column_definition}"
        )


def init_db():
    """Create and safely upgrade all ProjectShield database tables."""

    with get_connection() as connection:

        # =================================================
        # 1. EXISTING CORE TABLES
        # =================================================

        connection.executescript("""
        CREATE TABLE IF NOT EXISTS users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            full_name TEXT NOT NULL,
            email TEXT NOT NULL UNIQUE COLLATE NOCASE,
            password_hash TEXT NOT NULL,
            created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
        );

        CREATE TABLE IF NOT EXISTS projects (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            description TEXT,
            created_by INTEGER NOT NULL,
            status TEXT NOT NULL DEFAULT 'active'
                CHECK(status IN ('active', 'completed', 'on_hold')),
            created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
            updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
            FOREIGN KEY (created_by) REFERENCES users(id)
        );

        CREATE TABLE IF NOT EXISTS project_members (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            project_id INTEGER NOT NULL,
            user_id INTEGER NOT NULL,
            role TEXT NOT NULL DEFAULT 'member'
                CHECK(role IN ('leader', 'member')),
            joined_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
            UNIQUE(project_id, user_id),
            FOREIGN KEY (project_id) REFERENCES projects(id)
                ON DELETE CASCADE,
            FOREIGN KEY (user_id) REFERENCES users(id)
                ON DELETE CASCADE
        );

        CREATE TABLE IF NOT EXISTS tasks (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            project_id INTEGER NOT NULL,
            title TEXT NOT NULL,
            description TEXT,
            assigned_to INTEGER,
            created_by INTEGER NOT NULL,
            status TEXT NOT NULL DEFAULT 'todo'
                CHECK(status IN ('todo', 'in_progress', 'blocked', 'completed')),
            priority TEXT NOT NULL DEFAULT 'medium'
                CHECK(priority IN ('low', 'medium', 'high', 'critical')),
            progress INTEGER NOT NULL DEFAULT 0
                CHECK(progress BETWEEN 0 AND 100),
            due_date TEXT,
            created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
            updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
            FOREIGN KEY (project_id) REFERENCES projects(id)
                ON DELETE CASCADE,
            FOREIGN KEY (assigned_to) REFERENCES users(id),
            FOREIGN KEY (created_by) REFERENCES users(id)
        );

        CREATE TABLE IF NOT EXISTS project_updates (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            project_id INTEGER NOT NULL,
            created_by INTEGER NOT NULL,
            actual_budget REAL,
            completion_percentage REAL
                CHECK(completion_percentage IS NULL OR
                      completion_percentage BETWEEN 0 AND 100),
            quality_score REAL
                CHECK(quality_score IS NULL OR
                      quality_score BETWEEN 1 AND 5),
            schedule_delay_days INTEGER,
            notes TEXT,
            created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
            FOREIGN KEY (project_id) REFERENCES projects(id)
                ON DELETE CASCADE,
            FOREIGN KEY (created_by) REFERENCES users(id)
        );

        CREATE TABLE IF NOT EXISTS activity_logs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            project_id INTEGER NOT NULL,
            actor_user_id INTEGER NOT NULL,
            action TEXT NOT NULL,
            entity_type TEXT NOT NULL,
            entity_id INTEGER,
            details TEXT,
            created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
            FOREIGN KEY (project_id) REFERENCES projects(id)
                ON DELETE CASCADE,
            FOREIGN KEY (actor_user_id) REFERENCES users(id)
        );

        CREATE TABLE IF NOT EXISTS notifications (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            recipient_user_id INTEGER NOT NULL,
            project_id INTEGER,
            message TEXT NOT NULL,
            notification_type TEXT NOT NULL DEFAULT 'general',
            is_read INTEGER NOT NULL DEFAULT 0
                CHECK(is_read IN (0, 1)),
            created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
            FOREIGN KEY (recipient_user_id) REFERENCES users(id)
                ON DELETE CASCADE,
            FOREIGN KEY (project_id) REFERENCES projects(id)
                ON DELETE CASCADE
        );

        CREATE INDEX IF NOT EXISTS idx_project_members_user
            ON project_members(user_id);

        CREATE INDEX IF NOT EXISTS idx_tasks_project
            ON tasks(project_id);

        CREATE INDEX IF NOT EXISTS idx_tasks_assigned
            ON tasks(assigned_to);

        CREATE INDEX IF NOT EXISTS idx_updates_project
            ON project_updates(project_id);

        CREATE INDEX IF NOT EXISTS idx_activity_project
            ON activity_logs(project_id);

        CREATE INDEX IF NOT EXISTS idx_notifications_recipient
            ON notifications(recipient_user_id, is_read);
        """)

        # =================================================
        # 2. PROJECT INFORMATION MIGRATION
        # =================================================

        project_columns = [
            "objectives TEXT",
            "scope TEXT",
            "planned_budget REAL CHECK (planned_budget IS NULL OR planned_budget >= 0)",
            "planned_duration_months REAL CHECK (planned_duration_months IS NULL OR planned_duration_months > 0)",
            "planned_start_date TEXT",
            "planned_end_date TEXT",

            # ProjectShield 2.0+
            "idea TEXT",
            "domain TEXT",
            "information_completeness REAL",
            "completion_requested_at TEXT",
            "completed_at TEXT",
            "completed_by INTEGER REFERENCES users(id)"
        ]

        for column in project_columns:
            add_column_if_missing(
                connection,
                "projects",
                column
            )

        # =================================================
        # 3. TASK EVALUATION MIGRATION
        # =================================================

        task_columns = [
            "start_date TEXT",
            "complexity INTEGER NOT NULL DEFAULT 3 CHECK (complexity BETWEEN 1 AND 5)",
            "quality_score REAL CHECK (quality_score IS NULL OR quality_score BETWEEN 1 AND 5)",
            "completed_at TEXT",
            "quality_reviewed_by INTEGER REFERENCES users(id)"
        ]

        for column in task_columns:
            add_column_if_missing(
                connection,
                "tasks",
                column
            )

        project_update_columns = [
            "work_completed TEXT",
            "work_in_progress TEXT",
            "blockers TEXT",
            "resource_issues TEXT",
            "delay_information TEXT",
            "remarks TEXT"
        ]

        for column in project_update_columns:
            add_column_if_missing(
                connection,
                "project_updates",
                column
            )

        connection.execute("""
            UPDATE tasks
            SET completed_at = updated_at
            WHERE status = 'completed'
              AND completed_at IS NULL
        """)

        # =================================================
        # 4. EXISTING EVALUATION SNAPSHOTS
        # =================================================

        connection.executescript("""
        CREATE TABLE IF NOT EXISTS evaluation_snapshots (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            project_id INTEGER NOT NULL,

            evaluation_type TEXT NOT NULL
                CHECK(evaluation_type IN (
                    'individual',
                    'team',
                    'overall'
                )),

            user_id INTEGER,

            completion_score REAL,
            deadline_score REAL,
            quality_score REAL,
            execution_score REAL,

            objectives_score REAL,
            planning_score REAL,
            collaboration_score REAL,

            overall_score REAL,
            data_completeness REAL,

            notes TEXT,

            calculated_by INTEGER NOT NULL,
            calculated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,

            FOREIGN KEY (project_id) REFERENCES projects(id)
                ON DELETE CASCADE,
            FOREIGN KEY (user_id) REFERENCES users(id),
            FOREIGN KEY (calculated_by) REFERENCES users(id)
        );

        CREATE INDEX IF NOT EXISTS idx_evaluation_project
            ON evaluation_snapshots(project_id);

        CREATE INDEX IF NOT EXISTS idx_evaluation_user
            ON evaluation_snapshots(user_id);

        CREATE INDEX IF NOT EXISTS idx_evaluation_type
            ON evaluation_snapshots(project_id, evaluation_type);
        """)

        # =================================================
        # 5. ACHIEVEMENT REPORTS
        # =================================================

        connection.executescript("""
        CREATE TABLE IF NOT EXISTS achievement_reports (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            project_id INTEGER NOT NULL,
            generated_by INTEGER NOT NULL,
            report_data_json TEXT NOT NULL,
            generated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,

            FOREIGN KEY (project_id) REFERENCES projects(id)
                ON DELETE CASCADE,
            FOREIGN KEY (generated_by) REFERENCES users(id)
        );

        CREATE INDEX IF NOT EXISTS idx_achievement_project
            ON achievement_reports(project_id);
        """)

        # =================================================
        # 6. DYNAMIC PROJECT PROFILES
        # =================================================

        connection.executescript("""
        CREATE TABLE IF NOT EXISTS project_profiles (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            project_id INTEGER NOT NULL UNIQUE,

            idea TEXT,
            domain TEXT,
            project_type TEXT,

            objectives_json TEXT,
            requirements_json TEXT,
            resources_json TEXT,
            feasibility_json TEXT,
            risks_json TEXT,
            expected_outcomes_json TEXT,

            profile_json TEXT,
            ml_features_json TEXT,

            information_completeness REAL NOT NULL DEFAULT 0
                CHECK(information_completeness BETWEEN 0 AND 100),

            updated_by INTEGER,
            created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
            updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,

            FOREIGN KEY (project_id) REFERENCES projects(id)
                ON DELETE CASCADE,
            FOREIGN KEY (updated_by) REFERENCES users(id)
        );

        CREATE TABLE IF NOT EXISTS questionnaire_responses (
            id INTEGER PRIMARY KEY AUTOINCREMENT,

            project_id INTEGER NOT NULL,
            question_id TEXT NOT NULL,
            question_text TEXT NOT NULL,
            answer_json TEXT,

            domain TEXT,
            question_category TEXT,

            updated_by INTEGER NOT NULL,
            created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
            updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,

            UNIQUE(project_id, question_id),

            FOREIGN KEY (project_id) REFERENCES projects(id)
                ON DELETE CASCADE,
            FOREIGN KEY (updated_by) REFERENCES users(id)
        );

        CREATE INDEX IF NOT EXISTS idx_questionnaire_project
            ON questionnaire_responses(project_id);
        """)

        connection.executescript("""
        CREATE TABLE IF NOT EXISTS project_risk_analyses (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            project_id INTEGER NOT NULL,
            analyzed_by INTEGER NOT NULL,
            input_features_json TEXT NOT NULL,
            result_json TEXT NOT NULL,
            created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,

            FOREIGN KEY (project_id) REFERENCES projects(id)
                ON DELETE CASCADE,
            FOREIGN KEY (analyzed_by) REFERENCES users(id)
        );

        CREATE INDEX IF NOT EXISTS idx_project_risk_analyses_project
            ON project_risk_analyses(project_id, created_at DESC, id DESC);
        """)

        # =================================================
        # 7. COMPLETION REQUEST AND APPROVAL WORKFLOW
        # =================================================

        connection.executescript("""
        CREATE TABLE IF NOT EXISTS completion_requests (
            id INTEGER PRIMARY KEY AUTOINCREMENT,

            project_id INTEGER NOT NULL,
            requested_by INTEGER NOT NULL,

            request_note TEXT,

            status TEXT NOT NULL DEFAULT 'pending'
                CHECK(status IN (
                    'pending',
                    'approved',
                    'rejected',
                    'withdrawn'
                )),

            reviewed_by INTEGER,
            review_note TEXT,

            requested_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
            reviewed_at TEXT,

            FOREIGN KEY (project_id) REFERENCES projects(id)
                ON DELETE CASCADE,
            FOREIGN KEY (requested_by) REFERENCES users(id),
            FOREIGN KEY (reviewed_by) REFERENCES users(id)
        );

        CREATE INDEX IF NOT EXISTS idx_completion_project
            ON completion_requests(project_id, status);

        CREATE INDEX IF NOT EXISTS idx_completion_requester
            ON completion_requests(requested_by);

        CREATE UNIQUE INDEX IF NOT EXISTS idx_one_pending_completion_request
            ON completion_requests(project_id)
            WHERE status = 'pending';
        """)

        # =================================================
        # 8. PUSH NOTIFICATION DEVICE REGISTRATION
        # =================================================

        connection.executescript("""
        CREATE TABLE IF NOT EXISTS push_tokens (
            id INTEGER PRIMARY KEY AUTOINCREMENT,

            user_id INTEGER NOT NULL,
            device_token TEXT NOT NULL UNIQUE,

            platform TEXT NOT NULL DEFAULT 'android'
                CHECK(platform IN ('android', 'ios', 'web')),

            device_name TEXT,
            is_active INTEGER NOT NULL DEFAULT 1
                CHECK(is_active IN (0, 1)),

            created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
            updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,

            FOREIGN KEY (user_id) REFERENCES users(id)
                ON DELETE CASCADE
        );

        CREATE INDEX IF NOT EXISTS idx_push_tokens_user
            ON push_tokens(user_id, is_active);
        """)

        # =================================================
        # 9. NOTIFICATION ENHANCEMENTS
        # =================================================

        notification_columns = [
            "title TEXT",
            "payload_json TEXT",
            "action_url TEXT",
            "read_at TEXT",
            "push_status TEXT NOT NULL DEFAULT 'pending'",
            "push_attempted_at TEXT",
            "push_error TEXT"
        ]

        for column in notification_columns:
            add_column_if_missing(
                connection,
                "notifications",
                column
            )

        add_column_if_missing(
            connection,
            "notifications",
            "dedupe_key TEXT"
        )

        connection.execute("""
            CREATE INDEX IF NOT EXISTS idx_notifications_created
            ON notifications(recipient_user_id, created_at DESC)
        """)

        connection.execute("""
            CREATE UNIQUE INDEX IF NOT EXISTS idx_notifications_dedupe_key
            ON notifications(dedupe_key)
            WHERE dedupe_key IS NOT NULL
        """)

        # =================================================
        # 10. DATABASE MIGRATION TRACKING
        # =================================================

        connection.executescript("""
        CREATE TABLE IF NOT EXISTS schema_migrations (
            version INTEGER PRIMARY KEY,
            description TEXT NOT NULL,
            applied_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
        );

        INSERT OR IGNORE INTO schema_migrations (
            version,
            description
        )
        VALUES (
            2,
            'ProjectShield 2.0+ project profiles, notifications and completion workflow'
        );

        INSERT OR IGNORE INTO schema_migrations (
            version,
            description
        )
        VALUES (
            3,
            'Project risk analysis history'
        );

        INSERT OR IGNORE INTO schema_migrations (
            version,
            description
        )
        VALUES (
            4,
            'Project monitoring details, task start dates and deduplicated notifications'
        );
        """)

    connection.close()

    print("ProjectShield 2.0+ database initialized successfully.")


if __name__ == "__main__":
    init_db()
