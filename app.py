import os
import shutil
import threading
from pathlib import Path

from flask import Flask, jsonify, request, send_from_directory, url_for
from werkzeug.utils import secure_filename


BASE_DIR = Path(__file__).resolve().parent
UPLOAD_DIR = Path(os.environ.get("UPLOAD_DIR", BASE_DIR / "uploads")).resolve()
UPLOAD_DIR.mkdir(parents=True, exist_ok=True)

app = Flask(__name__)
app.config["MAX_CONTENT_LENGTH"] = 1024 * 1024 * 1024
save_lock = threading.Lock()


def describe_file(path: Path) -> dict:
    stat = path.stat()
    return {
        "name": path.name,
        "size": stat.st_size,
        "modified": stat.st_mtime,
        "url": url_for("download_file", filename=path.name),
    }


@app.get("/")
def home():
    return send_from_directory(BASE_DIR, "index.html")


@app.get("/api/files")
def list_files():
    files = [
        describe_file(path)
        for path in UPLOAD_DIR.iterdir()
        if path.is_file() and not path.is_symlink()
    ]
    files.sort(key=lambda item: item["modified"], reverse=True)
    return jsonify(files)


@app.post("/api/files")
def upload_files():
    uploaded_files = request.files.getlist("files")
    if not uploaded_files or all(not file.filename for file in uploaded_files):
        return jsonify({"error": "Sélectionnez au moins un fichier."}), 400

    named_files = []
    for uploaded_file in uploaded_files:
        filename = secure_filename(uploaded_file.filename or "")
        if not filename:
            return jsonify({"error": "Un fichier possède un nom invalide."}), 400
        named_files.append((uploaded_file, filename))

    saved_files = []
    for uploaded_file, filename in named_files:
        with save_lock:
            candidate = Path(filename)
            stem, suffix = candidate.stem, candidate.suffix
            counter = 1
            while True:
                available_name = (
                    filename if counter == 1 else f"{stem} ({counter}){suffix}"
                )
                destination = UPLOAD_DIR / available_name
                try:
                    descriptor = os.open(
                        destination, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o644
                    )
                    break
                except FileExistsError:
                    counter += 1

            try:
                with os.fdopen(descriptor, "wb") as target:
                    shutil.copyfileobj(uploaded_file.stream, target)
            except Exception:
                destination.unlink(missing_ok=True)
                raise

        saved_files.append(describe_file(destination))

    return jsonify({"files": saved_files}), 201


@app.get("/files/<path:filename>")
def download_file(filename):
    return send_from_directory(UPLOAD_DIR, filename, as_attachment=True)


@app.errorhandler(413)
def request_too_large(_error):
    return jsonify({"error": "Le fichier dépasse la limite de 1 Go."}), 413


if __name__ == "__main__":
    host = os.environ.get("HOST", "127.0.0.1")
    port = int(os.environ.get("PORT", "8000"))
    app.run(host=host, port=port)
