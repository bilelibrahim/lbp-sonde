# Sonde de disponibilité — le-bon-plan.com

Vérifie toutes les 5 minutes que [le-bon-plan.com](https://le-bon-plan.com) répond
correctement, et alerte dans le cas contraire.

## Pourquoi un dépôt séparé, et public

Une surveillance hébergée par ce qu'elle surveille ne peut rien signaler : quand la
machine s'arrête, l'observateur s'arrête avec elle. Cette sonde s'exécute donc sur
l'infrastructure de GitHub, indépendante du serveur du site.

Le dépôt est public parce que les minutes GitHub Actions y sont illimitées — ce qui
autorise un passage toutes les 5 minutes. Sur un dépôt privé, la facturation à la
minute supérieure imposerait un intervalle de 30 minutes, insuffisant pour repérer
une panne de quelques minutes.

En contrepartie, tout est visible ici : code et journaux d'exécution. On n'y trouve
donc aucun détail d'infrastructure — seulement ce que n'importe quel visiteur
constate déjà : le site répond, ou il ne répond pas.

## Ce qui est vérifié

| | contrôle | ce que ça attrape |
|---|---|---|
| 1 | HTTP 200 | serveur arrêté, erreur 5xx, certificat expiré, panne DNS |
| 2 | `<title>` attendu | page d'erreur servie par un intermédiaire |
| 3 | au moins un lien `/g/` | application qui répond mais ne rend plus aucun contenu |

Le troisième est le plus important. Une application peut renvoyer 200 avec le bon
titre et une page vide lorsque sa source de données ne répond plus : une sonde qui
ne regarde que le code HTTP — ou pire, que le certificat — reste verte pendant ce
type de panne.

Trois tentatives espacées de 20 secondes sont nécessaires avant de conclure : un
échec isolé ne prouve rien.

## Alertes

- **Sans configuration** : le job échoue, et GitHub envoie un e-mail au propriétaire
  du dépôt (réglage par défaut pour les workflows en échec).
- **Facultatif** : renseigner le secret `DISCORD_WEBHOOK_URL` pour recevoir aussi un
  message Discord.

Aucun ticket n'est ouvert ici : il serait public, et signalerait les pannes en clair.

## Éprouver la chaîne d'alerte

Attendre une panne réelle est un mauvais test. Pour la rejouer à la demande :

```bash
gh workflow run sonde.yml -f url_test="https://127.0.0.1:9/"
```

Le workflow suit alors tout le chemin d'alerte sur une adresse morte, sans toucher au
site.

## Limites connues

- Le cron de GitHub Actions n'est pas ponctuel : des décalages de 5 à 15 minutes sont
  courants aux heures chargées. L'intervalle réel est « au moins 5 minutes ».
- GitHub désactive les workflows planifiés d'un dépôt resté 60 jours sans activité.
  Il faut alors les réactiver depuis l'onglet Actions.
