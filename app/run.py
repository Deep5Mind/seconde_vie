"""Point d'entrée de l'application Seconde Vie.

En local :      python run.py            (http://127.0.0.1:5000)
Sur Render :    gunicorn run:app         (voir render.yaml)
"""
import os

from seconde_vie import create_app

app = create_app()

if __name__ == "__main__":
    app.run(host="127.0.0.1", port=int(os.getenv("PORT", "5000")),
            debug=os.getenv("FLASK_DEBUG", "0") == "1")
