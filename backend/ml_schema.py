import math


ML_FEATURE_SCHEMA = {
    "project_type": "category",
    "industry": "category",
    "methodology": "category",
    "complexity": "category",
    "priority": "category",
    "team_size": "integer",
    "team_avg_experience_years": "number",
    "planned_budget_uah": "number",
    "planned_duration_months": "number",
    "planned_effort_hours": "number",
    "resource_utilization_pct": "number",
    "requirements_volatility_pct": "number",
    "dependency_count": "integer",
    "vendor_count": "integer",
    "risk_register_count": "integer",
    "risk_mitigation_maturity_1_5": "integer",
    "stakeholder_engagement_1_5": "integer",
    "expected_change_requests": "integer",
    "expected_team_turnover_pct": "number",
    "legacy_integration_required": "integer",
    "data_quality_maturity_1_5": "integer",
    "security_requirements_level_1_5": "integer",
    "governance_maturity_1_5": "integer",
}

ML_FEATURE_NAMES = tuple(ML_FEATURE_SCHEMA)
ML_INTEGER_FEATURES = frozenset(
    name
    for name, kind in ML_FEATURE_SCHEMA.items()
    if kind == "integer"
)

ML_FEATURE_RANGES = {
    "team_size": (1, None),
    "team_avg_experience_years": (0, None),
    "planned_budget_uah": (0, None),
    "planned_duration_months": (1, None),
    "planned_effort_hours": (0, None),
    "resource_utilization_pct": (0, 100),
    "requirements_volatility_pct": (0, 100),
    "dependency_count": (0, None),
    "vendor_count": (0, None),
    "risk_register_count": (0, None),
    "risk_mitigation_maturity_1_5": (1, 5),
    "stakeholder_engagement_1_5": (1, 5),
    "expected_change_requests": (0, None),
    "expected_team_turnover_pct": (0, 100),
    "legacy_integration_required": (0, 1),
    "data_quality_maturity_1_5": (1, 5),
    "security_requirements_level_1_5": (1, 5),
    "governance_maturity_1_5": (1, 5),
}


def missing_ml_features(features):
    return [
        name
        for name in ML_FEATURE_NAMES
        if name not in features
        or features[name] is None
        or (
            isinstance(features[name], str)
            and not features[name].strip()
        )
    ]


def invalid_ml_features(features):
    invalid = []

    for name, kind in ML_FEATURE_SCHEMA.items():
        if name not in features or features[name] is None:
            continue

        value = features[name]

        if kind == "category":
            if not isinstance(value, str) or not value.strip():
                invalid.append(name)
            continue

        if isinstance(value, bool) or not isinstance(value, (int, float)):
            invalid.append(name)
            continue

        number = float(value)
        if not math.isfinite(number):
            invalid.append(name)
            continue

        if kind == "integer" and not number.is_integer():
            invalid.append(name)
            continue

        minimum, maximum = ML_FEATURE_RANGES[name]
        if number < minimum or (maximum is not None and number > maximum):
            invalid.append(name)

    return invalid


def normalize_ml_features(features):
    normalized = {}

    for name, kind in ML_FEATURE_SCHEMA.items():
        value = features[name]
        normalized[name] = (
            value.strip()
            if kind == "category"
            else int(value)
            if kind == "integer"
            else float(value)
        )

    return normalized
