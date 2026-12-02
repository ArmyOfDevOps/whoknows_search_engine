# Generates openapi.json from the routes and docstrings in src/backend/app.py
#
#   pip install flask apispec apispec-webframeworks pyyaml
#   python docs/openapi/generate_openapi.py
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "src", "backend"))

from apispec import APISpec
from apispec_webframeworks.flask import FlaskPlugin

import app as whoknows

spec = APISpec(title="WhoKnows", version="0.1.0", openapi_version="3.1.0", plugins=[FlaskPlugin()])

spec.components.schema("Page", {
    "type": "object",
    "properties": {
        "title": {"type": "string"},
        "url": {"type": "string"},
        "language": {"type": "string"},
        "last_updated": {"type": ["string", "null"]},
        "content": {"type": "string"},
    },
})
spec.components.schema("SearchResults", {
    "type": "object",
    "properties": {"search_results": {"type": "array", "items": {"$ref": "#/components/schemas/Page"}}},
})
spec.components.schema("LoginForm", {
    "type": "object",
    "required": ["username", "password"],
    "properties": {"username": {"type": "string"}, "password": {"type": "string"}},
})
spec.components.schema("RegisterForm", {
    "type": "object",
    "required": ["username", "email", "password", "password2"],
    "properties": {
        "username": {"type": "string"},
        "email": {"type": "string"},
        "password": {"type": "string"},
        "password2": {"type": "string"},
    },
})

with whoknows.app.test_request_context():
    for rule in whoknows.app.url_map.iter_rules():
        if rule.endpoint != "static":
            spec.path(view=whoknows.app.view_functions[rule.endpoint])

with open(os.path.join(HERE, "openapi.json"), "w") as f:
    json.dump(spec.to_dict(), f, indent=2)
print("Wrote docs/openapi/openapi.json")
