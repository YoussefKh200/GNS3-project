<?php
$user = $_SERVER['REMOTE_USER'] ?? 'inconnu';
?>
<!DOCTYPE html>
<html lang="fr">
<head>
    <meta charset="UTF-8">
    <title>Espace Direction — Byzacia Agro Sousse</title>
    <style>
        body { font-family: system-ui, sans-serif; background: #f8fafc; padding: 3rem; color: #0f172a; }
        .box { max-width: 640px; margin: auto; background: #fff; padding: 2rem; border-left: 5px solid #1b4332; border-radius: 6px; box-shadow: 0 2px 8px rgba(0,0,0,0.08); }
    </style>
</head>
<body>
<div class="box">
    <h1>Accès Direction Autorisé</h1>
    <p>Authentification HTTP Basic (<code>.htaccess</code> local sans redémarrage Apache) validée pour l'utilisateur : <strong><?= htmlspecialchars($user) ?></strong>.</p>
    <p><a href="/">← Retour au portail Byzacia Agro</a></p>
</div>
</body>
</html>
