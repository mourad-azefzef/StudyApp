# StudyApp

**StudyApp** est une application mobile de gestion et de suivi des sessions d'étude. Elle aide les étudiants à organiser leur travail, suivre leur progression et étudier avec leurs amis.

## Fonctionnalités principales

- **Authentification** : inscription, connexion et gestion du profil.
- **Sessions d'étude** : chronomètre, suivi du temps et pauses.
- **Pomodoro** : organisation des périodes de concentration.
- **Défis** : objectifs, compétitions et classements.
- **Amis et social** : invitations, activités et interactions.
- **Statistiques** : suivi du temps d'étude, progression et séries.
- **Gamification** : XP, niveaux et récompenses.
- **Salles d'étude** : création, participation et messagerie en temps réel.
- **Planning** : calendrier et gestion des tâches.
- **Ambiances sonores** : sons pour accompagner les sessions.
- **Notifications** : rappels et notifications de l'application.

## Technologies utilisées

### Application mobile
- Flutter
- Dart
- SignalR
- Dio
- Just Audio
- Flutter Local Notifications

### Backend
- C#
- ASP.NET Core 8
- Entity Framework Core
- SignalR
- JWT

### Base de données et déploiement
- PostgreSQL
- Docker
- Docker Compose
- Nginx

## Architecture du projet

```text
StudyApp/
├── backend/
│   ├── Api/
│   └── Tests/
├── mobile/
│   ├── lib/
│   ├── assets/
│   └── android/
└── deploy/
    ├── docker-compose.yml
    ├── nginx/
    └── scripts/
```

## Prérequis

- Flutter SDK
- Dart SDK
- .NET 8 SDK
- Docker Desktop
- Android Studio (pour le développement Android)

## Installation

### 1. Cloner le projet

```bash
git clone <URL_DU_DEPOT>
cd StudyApp
```

### 2. Configurer le backend

Créer le fichier de configuration local à partir du modèle :

```powershell
Copy-Item deploy/.env.example deploy/.env
```

Modifier `deploy/.env` avec ses propres identifiants et clés secrètes.

### 3. Démarrer les services

```powershell
docker compose -f deploy/docker-compose.yml up -d --build
```

### 4. Installer les dépendances Flutter

```powershell
cd mobile
flutter pub get
```

### 5. Lancer l'application

```powershell
flutter run
```

## Vérification du projet

Backend :

```powershell
dotnet build .\backend\Api\Api.csproj
dotnet test .\backend\Tests
```

Application mobile :

```powershell
cd mobile
flutter analyze
flutter test
```

## Sécurité

- Ne jamais publier le fichier `.env`.
- Ne jamais publier de clés privées ou de mots de passe.
- Utiliser des valeurs personnelles et sécurisées dans la configuration locale.
- Le fichier `.env.example` sert uniquement de modèle.

## Auteur

Projet StudyApp — Application de suivi et d'organisation des études.

---
