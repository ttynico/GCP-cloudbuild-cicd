import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(__file__)))

from main import app  # noqa: E402


def client():
    app.config["TESTING"] = True
    return app.test_client()


def test_health_returns_ok():
    resp = client().get("/health")
    assert resp.status_code == 200
    assert resp.get_json() == {"status": "ok"}


def test_index_reports_version(monkeypatch):
    monkeypatch.setenv("APP_VERSION", "abc1234")
    body = client().get("/").get_json()
    assert body["version"] == "abc1234"
    assert body["service"] == "cloudbuild-cicd-demo"


def test_unknown_route_is_404():
    assert client().get("/does-not-exist").status_code == 404
