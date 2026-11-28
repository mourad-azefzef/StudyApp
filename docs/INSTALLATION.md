# Guide d'installation (serveur local, sans Cloud)

## Prerequis serveur
Docker + Docker Compose, 4 coeurs / 8 Go RAM / SSD 256 Go (indicatif, cahier section 3.3), IP locale fixe.

## 1. Serveur
```
.\apply-patches.ps1
cd deploy
copy .env.example .env      # modifier DB_PASSWORD et JWT_KEY (32+ caracteres)
.\scripts\gen-cert.ps1 192.168.1.50
docker compose up -d --build
docker compose ps
```
Les migrations EF sont appliquees automatiquement au demarrage de l'API, les 5 badges sont crees.
Ouvrir uniquement les ports 80/443 sur le reseau prive. Acces distant : VPN, jamais d'exposition directe sur Internet.

## 2. Application mobile
1. Dans `mobile/lib/services/api_service.dart`, remplacer `apiBase` par `https://192.168.1.50`.
2. Installer `deploy/nginx/certs/server.crt` sur les telephones (Parametres > Securite > Installer un certificat CA).
   Android n'accepte les certificats utilisateur que si l'app l'autorise : pour un APK de test, ajouter
   `android:networkSecurityConfig` ou rester en HTTP pendant la phase de test.
3. Construire : `flutter build apk --release` (APK dans `mobile/build/app/outputs/flutter-apk/`).
4. iOS : ouvrir `mobile/ios` dans Xcode (Mac requis), signer et deployer sur le reseau local.

## 3. Verification
- `https://<ip>/swagger` repond. - Inscription/connexion depuis le telephone. - Une seance se lance et survit a la fermeture de l'app.
