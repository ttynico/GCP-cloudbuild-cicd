"""Minimal API deployed to Cloud Run by the Cloud Build pipeline."""
import os

from flask import Flask, jsonify

app = Flask(__name__)


@app.get("/")
def index():
    return jsonify(
        service="cloudbuild-cicd-demo",
        version=os.environ.get("APP_VERSION", "dev"),
        message="Deployed automatically by Cloud Build",
    )


@app.get("/health")
def health():
    return jsonify(status="degraded")


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.environ.get("PORT", 8080)))
