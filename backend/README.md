# Notes d'utilisation

## Installation

### Prérequis

Le springboard généré par `springboard-plugin` fournit déjà ce dont l'explorateur a besoin :

- un conteneur `redis` (`redis:7.4.0-alpine`) et un conteneur `opensearch` (`docker-compose.yml`) ;
- la configuration partagée `explorerConfig` (`ent-core.json.template`) :

```json
"explorerConfig": {
  "enabled": true,
  "postgres": false,
  "redis": true
}
```

Sur un springboard plus ancien, ajouter ces deux éléments.

### Build app

```sh
./build.sh init clean install
```

Le build Maven tourne dans Docker ; le front est dans `../frontend` (son propre `build.sh`).

## Réindexation

Pour vider puis reconstruire l'index d'une application (ressources et dossiers), appeler sur l'ENT visé, avec un compte super-administrateur (`SuperAdminFilter`) :

```
GET /explorer/reindex/<application>/<type>?include_folders=true&drop=true
```

Par exemple `/explorer/reindex/exercizer/subject` ou `/explorer/reindex/blog/blog`.

## Hacks 
- Pour augmenter la taille de la file Mongo :
```
 "mongoConfig": {
           "maxWaitQueueSize": 10000,
           "username": "web-education",
           
```