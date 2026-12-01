<?php
// ============================================================================
// BYZACIA AGRO — VirtualHost 2 : BACKEND ADMIN COMPLET (erp.sousse.byzacia.tn)
// Accessible uniquement au poste Admin (VLAN 99) : CRUD + Vue SGBD & Logs
// ============================================================================
mysqli_report(MYSQLI_REPORT_OFF);

$db_host = '172.16.0.195';
$flash_msg = '';
$flash_type = 'ok';

$db = @new mysqli($db_host, 'app_byzacia', 'ByzaciaApp_2026!', 'byzacia');
if ($db->connect_errno) {
    die("<h1>Erreur de connexion a srv-sgbd (172.16.0.195)</h1><p>" . htmlspecialchars($db->connect_error) . "</p>");
}
$db->set_charset('utf8mb4');

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $action = $_POST['action'] ?? '';
    if ($action === 'create') {
        $code   = trim($_POST['code_lot'] ?? '');
        $var    = trim($_POST['variete'] ?? '');
        $acid   = (float)($_POST['acidite'] ?? 0.30);
        $vol    = (int)($_POST['volume_litres'] ?? 1000);
        $statut = $_POST['statut'] ?? 'En cuve';
        $date_p = $_POST['date_production'] ?? date('Y-m-d');

        $stmt = $db->prepare("INSERT INTO lots_huile (code_lot, variete, acidite, volume_litres, statut, date_production) VALUES (?, ?, ?, ?, ?, ?)");
        $stmt->bind_param('ssdiss', $code, $var, $acid, $vol, $statut, $date_p);
        if ($stmt->execute()) {
            $flash_msg = "CREATE réussi : lot « {$code} » ajouté dans srv-sgbd (visible immédiatement sur le Frontend Utilisateur).";
        } else {
            $flash_type = 'err';
            $flash_msg = "Erreur CREATE : " . $stmt->error;
        }
        $stmt->close();
    } elseif ($action === 'update') {
        $id     = (int)($_POST['id'] ?? 0);
        $acid   = (float)($_POST['acidite'] ?? 0.30);
        $vol    = (int)($_POST['volume_litres'] ?? 0);
        $statut = $_POST['statut'] ?? 'En cuve';

        $stmt = $db->prepare("UPDATE lots_huile SET acidite = ?, volume_litres = ?, statut = ? WHERE id = ?");
        $stmt->bind_param('disi', $acid, $vol, $statut, $id);
        if ($stmt->execute()) {
            $flash_msg = "UPDATE réussi : lot #{$id} modifié dans srv-sgbd.";
        } else {
            $flash_type = 'err';
            $flash_msg = "Erreur UPDATE : " . $stmt->error;
        }
        $stmt->close();
    } elseif ($action === 'delete') {
        $id = (int)($_POST['id'] ?? 0);
        $stmt = $db->prepare("DELETE FROM lots_huile WHERE id = ?");
        $stmt->bind_param('i', $id);
        if ($stmt->execute()) {
            $flash_msg = "DELETE réussi : lot #{$id} supprimé de srv-sgbd.";
        } else {
            $flash_type = 'err';
            $flash_msg = "Suppression bloquée par contrainte d'intégrité InnoDB (FOREIGN KEY commandes_clients) : " . $stmt->error;
        }
        $stmt->close();
    }
}

$lots = [];
$res = $db->query("SELECT * FROM lots_huile ORDER BY id DESC");
if ($res) {
    while ($row = $res->fetch_assoc()) {
        $lots[] = $row;
    }
}

$edit_lot = null;
if (isset($_GET['edit'])) {
    $edit_id = (int)$_GET['edit'];
    foreach ($lots as $l) {
        if ((int)$l['id'] === $edit_id) {
            $edit_lot = $l;
            break;
        }
    }
}

// Lecture des visites Frontend recentes et de l'etat des moteurs de tables SGBD
$visites = [];
$r_vis = $db->query("SELECT page_consultee, ip_client, date_visite FROM journal_visites ORDER BY id DESC LIMIT 8");
if ($r_vis) {
    while ($v = $r_vis->fetch_assoc()) {
        $visites[] = $v;
    }
}

$tables_info = [];
$r_tbl = $db->query("SHOW TABLE STATUS FROM byzacia");
if ($r_tbl) {
    while ($t = $r_tbl->fetch_assoc()) {
        $tables_info[] = $t;
    }
}
$mysql_ver = $db->server_info;
$db->close();
?>
<!DOCTYPE html>
<html lang="fr">
<head>
    <meta charset="UTF-8">
    <title>Administration ERP &amp; SGBD — Byzacia Agro Sousse</title>
    <style>
        body { font-family: system-ui, sans-serif; margin: 0; background: #0f172a; color: #e2e8f0; }
        header { background: #1e293b; border-bottom: 2px solid #f59e0b; padding: 1.2rem 2rem; display: flex; justify-content: space-between; align-items: center; }
        header a { color: #fbbf24; text-decoration: none; font-weight: 600; margin-left: 1rem; }
        main { max-width: 1160px; margin: 1.5rem auto; padding: 0 1rem; }
        .card { background: #1e293b; border: 1px solid #334155; border-radius: 8px; padding: 1.25rem 1.5rem; margin-bottom: 1.5rem; }
        h3 { margin-top: 0; color: #f8fafc; }
        .alert { padding: 0.85rem 1rem; border-radius: 6px; margin-bottom: 1rem; font-weight: 600; }
        .alert.ok { background: #064e3b; color: #a7f3d0; border: 1px solid #10b981; }
        .alert.err { background: #7f1d1d; color: #fecaca; border: 1px solid #ef4444; }
        table { width: 100%; border-collapse: collapse; margin-top: 0.6rem; font-size: 0.9rem; }
        th, td { padding: 0.55rem 0.75rem; border-bottom: 1px solid #334155; text-align: left; }
        th { background: #0f172a; color: #94a3b8; }
        form.grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(155px, 1fr)); gap: 0.75rem; align-items: end; }
        label { display: block; font-size: 0.8rem; font-weight: 600; margin-bottom: 0.25rem; color: #cbd5e1; }
        input, select { width: 100%; box-sizing: border-box; padding: 0.45rem 0.6rem; border: 1px solid #475569; border-radius: 5px; background: #0f172a; color: #fff; }
        button { padding: 0.5rem 0.9rem; border: none; border-radius: 5px; cursor: pointer; font-weight: 700; color: #0f172a; background: #f59e0b; }
        button.del { background: #ef4444; color: #fff; padding: 0.35rem 0.65rem; font-size: 0.8rem; }
        a.edit { display: inline-block; padding: 0.35rem 0.65rem; background: #38bdf8; color: #0f172a; border-radius: 5px; text-decoration: none; font-size: 0.8rem; font-weight: 700; margin-right: 0.3rem; }
        .cols { display: grid; grid-template-columns: 1fr 1fr; gap: 1.25rem; }
        code { background: #0f172a; color: #38bdf8; padding: 0.15rem 0.4rem; border-radius: 4px; }
    </style>
</head>
<body>
<header>
    <div>
        <h2 style="margin:0;color:#fbbf24;">Panneau Administrateur Complet — ERP &amp; Supervision SGBD</h2>
        <small>Connecté depuis <code><?= htmlspecialchars($_SERVER['REMOTE_ADDR'] ?? '') ?></code> (VLAN 99 Admin-IT) · Web <code>172.16.0.194</code> (<code><?= htmlspecialchars(php_sapi_name()) ?></code>) ↔ SGBD <code>172.16.0.195</code> (MySQL <code><?= htmlspecialchars($mysql_ver) ?></code>)</small>
    </div>
    <div>
        <a href="/sql.php">Console SQL Directe →</a>
        <a href="http://portail.sousse.byzacia.tn/">Voir le Frontend Utilisateur →</a>
    </div>
</header>
<main>
    <?php if ($flash_msg !== ''): ?>
        <div class="alert <?= $flash_type ?>"><?= htmlspecialchars($flash_msg) ?></div>
    <?php endif; ?>

    <div class="card">
        <?php if ($edit_lot): ?>
            <h3>Modifier le lot #<?= (int)$edit_lot['id'] ?> — <code><?= htmlspecialchars($edit_lot['code_lot']) ?></code> (UPDATE)</h3>
            <form method="post" class="grid">
                <input type="hidden" name="action" value="update">
                <input type="hidden" name="id" value="<?= (int)$edit_lot['id'] ?>">
                <div><label>Acidité (%)</label><input type="number" step="0.01" name="acidite" value="<?= htmlspecialchars($edit_lot['acidite']) ?>" required></div>
                <div><label>Volume (Litres)</label><input type="number" name="volume_litres" value="<?= (int)$edit_lot['volume_litres'] ?>" required></div>
                <div>
                    <label>Statut</label>
                    <select name="statut">
                        <?php foreach (['En cuve', 'Conditionne', 'Expedie'] as $st): ?>
                            <option value="<?= $st ?>" <?= $edit_lot['statut'] === $st ? 'selected' : '' ?>><?= $st ?></option>
                        <?php endforeach; ?>
                    </select>
                </div>
                <div><button type="submit">Enregistrer UPDATE</button> <a href="/" style="color:#94a3b8;margin-left:0.5rem;">Annuler</a></div>
            </form>
        <?php else: ?>
            <h3>Ajouter un lot dans le SGBD (CREATE)</h3>
            <form method="post" class="grid">
                <input type="hidden" name="action" value="create">
                <div><label>Code Lot</label><input type="text" name="code_lot" placeholder="LOT-2026-004" required></div>
                <div><label>Variété</label><input type="text" name="variete" placeholder="Chemlali Extra Vierge" required></div>
                <div><label>Acidité (%)</label><input type="number" step="0.01" name="acidite" value="0.28" required></div>
                <div><label>Volume (L)</label><input type="number" name="volume_litres" value="1500" required></div>
                <div>
                    <label>Statut</label>
                    <select name="statut"><option value="En cuve">En cuve</option><option value="Conditionne">Conditionne</option><option value="Expedie">Expedie</option></select>
                </div>
                <div><label>Production</label><input type="date" name="date_production" value="<?= date('Y-m-d') ?>" required></div>
                <div><button type="submit">+ Créer dans SGBD</button></div>
            </form>
        <?php endif; ?>
    </div>

    <div class="card">
        <h3>Gestion CRUD complète des Lots sur <code>srv-sgbd (172.16.0.195)</code></h3>
        <table>
            <thead><tr><th>ID</th><th>Code Lot</th><th>Variété</th><th>Acidité</th><th>Volume</th><th>Statut</th><th>Date</th><th>Actions Admin</th></tr></thead>
            <tbody>
            <?php foreach ($lots as $lot): ?>
                <tr>
                    <td><?= (int)$lot['id'] ?></td>
                    <td><strong><?= htmlspecialchars($lot['code_lot']) ?></strong></td>
                    <td><?= htmlspecialchars($lot['variete']) ?></td>
                    <td><?= htmlspecialchars($lot['acidite']) ?> %</td>
                    <td><?= number_format((int)$lot['volume_litres'], 0, ',', ' ') ?> L</td>
                    <td><code><?= htmlspecialchars($lot['statut']) ?></code></td>
                    <td><?= htmlspecialchars($lot['date_production']) ?></td>
                    <td>
                        <a class="edit" href="?edit=<?= (int)$lot['id'] ?>">Modifier</a>
                        <form method="post" style="display:inline;" onsubmit="return confirm('Supprimer ce lot du SGBD ?');">
                            <input type="hidden" name="action" value="delete">
                            <input type="hidden" name="id" value="<?= (int)$lot['id'] ?>">
                            <button type="submit" class="del">Supprimer</button>
                        </form>
                    </td>
                </tr>
            <?php endforeach; ?>
            </tbody>
        </table>
    </div>

    <div class="cols">
        <div class="card">
            <h3>État interne des tables SGBD (Moteurs par table)</h3>
            <table>
                <thead><tr><th>Table</th><th>Moteur (Engine)</th><th>Lignes</th></tr></thead>
                <tbody>
                <?php foreach ($tables_info as $ti): ?>
                    <tr>
                        <td><code><?= htmlspecialchars($ti['Name']) ?></code></td>
                        <td><strong><?= htmlspecialchars($ti['Engine'] ?? '') ?></strong></td>
                        <td><?= (int)($ti['Rows'] ?? 0) ?></td>
                    </tr>
                <?php endforeach; ?>
                </tbody>
            </table>
        </div>
        <div class="card">
            <h3>Journal en direct des accès Frontend (<code>journal_visites</code>)</h3>
            <table>
                <thead><tr><th>IP Visiteur</th><th>Page</th><th>Horodatage</th></tr></thead>
                <tbody>
                <?php foreach ($visites as $v): ?>
                    <tr>
                        <td><code><?= htmlspecialchars($v['ip_client']) ?></code></td>
                        <td><?= htmlspecialchars($v['page_consultee']) ?></td>
                        <td><?= htmlspecialchars($v['date_visite']) ?></td>
                    </tr>
                <?php endforeach; ?>
                </tbody>
            </table>
        </div>
    </div>
</main>
</body>
</html>
