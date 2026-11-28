# Rapport de tests (a completer)

Date : ____  Testeur : ____  Version : ____

## Tests unitaires
`cd backend && dotnet test Tests/Tests.csproj` -> resultat : ____ (7 tests prevus : RG02, RG03, RG05)

## Criteres d'acceptation (cahier 10.1)
| # | Critere | Methode | Resultat |
|---|---|---|---|
| 1 | Creer un compte et se connecter | App ou Swagger register/login | |
| 2 | Lancer, suspendre, terminer une seance | App | |
| 3 | Seances correctement enregistrees | Historique + base | |
| 4 | Statistiques correctes | Comparer avec les seances | |
| 5 | Creer et rejoindre un defi | 2 comptes, code d'invitation | |
| 6 | Classement sans incoherence | 2 comptes etudient | |
| 7 | Recompenses automatiques | Terminer 1 seance -> First Step | |
| 8 | Notifications | Fin de phase Pomodoro (alerte dans l'app) | PARTIEL : pas de notification systeme |
| 9 | Coherence apres deconnexion | Fermer l'app en seance, rouvrir | |
| 10 | Android/iOS cibles | Emulateur / appareil | |

## Tests de regles
| Test | Attendu | Resultat |
|---|---|---|
| 2 start avec clientId differents | 409 | |
| 2 start avec meme clientId | 200, meme id | |
| pause sans seance | 404 | |
| register meme email | 409 | |
| login mauvais mot de passe | 401 | |
| GET profile sans token | 401 | |
| rejoindre un defi apres la date limite | 409 | |

## Tests de securite
Mot de passe hache (BCrypt, verifier `$2a$` en base) ; un utilisateur ne lit pas les donnees d'un autre ; defi prive refuse sans code.

## Charge
Non realise. Outil conseille : k6 sur /api/leaderboard/weekly et /api/statistics/dashboard.
