# Partage

Une petite plateforme locale pour envoyer des fichiers et les télécharger depuis un navigateur, sans compte utilisateur.

## Démarrer

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
python app.py
```

Ouvrez ensuite <http://127.0.0.1:8000>. Les fichiers sont conservés dans le dossier `uploads/`, à côté de `app.py`.

La limite est de 1 Go par envoi. Pour écouter sur une autre adresse ou un autre port, définissez `HOST` et `PORT` avant de démarrer le serveur.

## Déployer sur Alpine Linux 3.24 (LXC)

Copiez `app.py`, `index.html` et `deploy-alpine.sh` dans un dossier du conteneur, puis exécutez le script en root :

```sh
sh deploy-alpine.sh
```

Le script installe Flask et OpenRC, crée le service `partage` et le démarre au démarrage du conteneur. L'application sera disponible sur le port `8000`; les fichiers envoyés sont conservés dans `/var/lib/partage/uploads`.

Le serveur écoute sur les interfaces réseau du conteneur pour être accessible depuis le réseau local. Comme il n'y a pas d'authentification, limitez l'accès au port 8000 à un réseau de confiance.
