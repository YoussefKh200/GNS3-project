<?php
// ============================================================================
// BYZACIA AGRO — Console SQL Web Admin (protegee par .htaccess VLAN 99 Admin)
// Connexion a srv-sgbd (172.16.0.195) pour inspecter tables, grants et donnees
// ============================================================================
mysqli_report(MYSQLI_REPORT_OFF);

$sql = trim($_POST['sql'] ?? 'SELECT id, code_lot, variete, acidite, volume_litres, statut FROM lots_huile;');
$rows = [];
$cols = [];
$err  = '';
$affected = 0;

$db = @new mysqli('172.16.0.195', 'app_byzacia', 'ByzaciaApp_2026!', 'byzacia');
if ($db->connect_errno) {
    $err = $db->connect_error;
} else {
    $db->set_charset('utf8mb4');
    $res = $db->query($sql);
    if ($res === false) {
        $err = $db->error;
    } elseif ($res instanceof mysqli_result) {
        foreach ($res->fetch_fields() as $f) {
            $cols[] = $f->name;
        }
        while ($r = $res->fetch_assoc()) {
            $rows[] = $r;
        }
        $res->free();
    } else {
        $affected = $db->affected_rows;
    }
    $db->close();
}
?>
<!DOCTYPE html>
<html lang="fr">
<head>
    <meta charset="UTF-8">
    <title>Console SGBD Web — Admin Byzacia Agro</title>
    <style>
        body { font-family: system-ui, sans-serif; margin: 0; background: #0f172a; color: #e2e8f0; }
        header { background: #1e293b; border-bottom: 2px solid #38bdf8; padding: 1.2rem 2rem; display: flex; justify-content: space-between; align-items: center; }
        header a { color: #38bdf8; text-decoration: none; font-weight: 600; }
        main { max-width: 1100px; margin: 1.5rem auto; padding: 0 1rem; }
        .card { background: #1e293b; border: 1px solid #334155; border-radius: 8px; padding: 1.25rem; margin-bottom: 1.25rem; }
        textarea { width: 100%; height: 90px; box-sizing: border-box; font-family: monospace; font-size: 0.95rem; background: #020617; color: #38bdf8; border: 1px solid #475569; border-radius: 6px; padding: 0.75rem; }
        button { margin-top: 0.6rem; padding: 0.55rem 1.2rem; background: #38bdf8; color: #0f172a; border: none; border-radius: 6px; font-weight: 700; cursor: pointer; }
        table { width: 100%; border-collapse: collapse; margin-top: 0.75rem; font-size: 0.9rem; }
        th, td { padding: 0.55rem 0.75rem; border-bottom: 1px solid #334155; text-align: left; }
        th { background: #020617; color: #94a3b8; }
    </style>
</head>
<body>
<header>
    <h2 style="margin:0;color:#38bdf8;">Console SGBD Web — <code>srv-sgbd (172.16.0.195:3306)</code></h2>
    <a href="/">← Retour au Panneau ERP Admin</a>
</header>
<main>
    <div class="card">
        <form method="post">
            <label style="display:block;margin-bottom:0.4rem;font-weight:600;">Requête SQL sur la base <code>byzacia</code> :</label>
            <textarea name="sql"><?= htmlspecialchars($sql) ?></textarea>
            <button type="submit">Exécuter sur srv-sgbd</button>
        </form>
    </div>

    <div class="card">
        <?php if ($err !== ''): ?>
            <p style="color:#fca5a5;font-weight:600;">Erreur SQL : <?= htmlspecialchars($err) ?></p>
        <?php elseif (!empty($cols)): ?>
            <p style="color:#86efac;margin-top:0;"><?= count($rows) ?> ligne(s) retournée(s) :</p>
            <table>
                <thead><tr><?php foreach ($cols as $c): ?><th><?= htmlspecialchars($c) ?></th><?php endforeach; ?></tr></thead>
                <tbody>
                <?php foreach ($rows as $r): ?>
                    <tr><?php foreach ($cols as $c): ?><td><?= htmlspecialchars((string)($r[$c] ?? 'NULL')) ?></td><?php endforeach; ?></tr>
                <?php endforeach; ?>
                </tbody>
            </table>
        <?php else: ?>
            <p style="color:#86efac;">Requête exécutée avec succès (<?= (int)$affected ?> ligne(s) affectée(s)).</p>
        <?php endif; ?>
    </div>
</main>
</body>
</html>
