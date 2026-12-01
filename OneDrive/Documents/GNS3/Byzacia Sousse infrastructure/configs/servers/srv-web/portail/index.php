<?php
// ============================================================================
// BYZACIA AGRO — VirtualHost 1 : FRONTEND OFFICIEL (portail.sousse.byzacia.tn)
// Vue Client / Utilisateur : affiche uniquement les fonctionnalites autorisees
// ============================================================================
mysqli_report(MYSQLI_REPORT_OFF);

$client_ip = $_SERVER['REMOTE_ADDR'] ?? '';
$ip_long   = ip2long($client_ip);
$net_adm   = ip2long('172.16.0.224');
$mask_adm  = ~((1 << (32 - 28)) - 1);
$is_admin  = ($ip_long !== false && (($ip_long & $mask_adm) === ($net_adm & $mask_adm))) || $client_ip === '203.0.113.36';

// Filtres de recherche dynamiques (PHP + MySQL)
$q_search   = trim($_GET['q'] ?? '');
$f_statut   = trim($_GET['statut'] ?? '');
$f_tri      = trim($_GET['tri'] ?? 'recent');

$lots = [];
$stats = [
    'total_lots'   => 0,
    'total_litres' => 0,
    'avg_acidite'  => 0.0,
    'nb_commandes' => 0,
];
$export_destinations = [];
$db_ok = false;

$conn = @new mysqli('172.16.0.195', 'app_byzacia', 'ByzaciaApp_2026!', 'byzacia');
if (!$conn->connect_errno) {
    $db_ok = true;
    $conn->set_charset('utf8mb4');

    // Journalisation transparente de la visite dans la table MyISAM
    $stmt_log = $conn->prepare("INSERT INTO journal_visites (page_consultee, ip_client) VALUES (?, ?)");
    if ($stmt_log) {
        $uri = substr($_SERVER['REQUEST_URI'] ?? '/portail', 0, 120);
        $stmt_log->bind_param('ss', $uri, $client_ip);
        $stmt_log->execute();
        $stmt_log->close();
    }

    // KPI globaux de la recolte
    $r_kpi = $conn->query("SELECT COUNT(*) AS nb, COALESCE(SUM(volume_litres),0) AS vol, COALESCE(AVG(acidite),0) AS acid FROM lots_huile");
    if ($r_kpi && ($row_k = $r_kpi->fetch_assoc())) {
        $stats['total_lots']   = (int)$row_k['nb'];
        $stats['total_litres'] = (int)$row_k['vol'];
        $stats['avg_acidite']  = (float)$row_k['acid'];
    }
    $r_cmd = $conn->query("SELECT COUNT(*) AS nb FROM commandes_clients");
    if ($r_cmd && ($row_c = $r_cmd->fetch_assoc())) {
        $stats['nb_commandes'] = (int)$row_c['nb'];
    }
    $r_dest = $conn->query("SELECT DISTINCT pays_destination FROM commandes_clients ORDER BY pays_destination ASC");
    if ($r_dest) {
        while ($d = $r_dest->fetch_assoc()) {
            $export_destinations[] = $d['pays_destination'];
        }
    }

    // Construction securisee de la requete Catalogue avec filtres
    $sql = "SELECT id, code_lot, variete, acidite, volume_litres, statut, date_production FROM lots_huile WHERE 1=1";
    $params = [];
    $types  = '';

    if ($q_search !== '') {
        $sql .= " AND (code_lot LIKE ? OR variete LIKE ?)";
        $like = '%' . $q_search . '%';
        $params[] = $like;
        $params[] = $like;
        $types .= 'ss';
    }
    if (in_array($f_statut, ['En cuve', 'Conditionne', 'Expedie'], true)) {
        $sql .= " AND statut = ?";
        $params[] = $f_statut;
        $types .= 's';
    }

    if ($f_tri === 'acidite') {
        $sql .= " ORDER BY acidite ASC, id DESC";
    } elseif ($f_tri === 'volume') {
        $sql .= " ORDER BY volume_litres DESC, id DESC";
    } else {
        $sql .= " ORDER BY date_production DESC, id DESC";
    }

    $stmt = $conn->prepare($sql);
    if ($stmt) {
        if ($types !== '') {
            $stmt->bind_param($types, ...$params);
        }
        $stmt->execute();
        $res = $stmt->get_result();
        while ($row = $res->fetch_assoc()) {
            $lots[] = $row;
        }
        $stmt->close();
    }
    $conn->close();
}
?>
<!DOCTYPE html>
<html lang="fr">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Byzacia Agro — Huiles d'Olive Vierge Extra de Tunisie</title>
    <style>
        :root {
            --olive-dark: #163020;
            --olive-main: #2d5a27;
            --olive-light: #eef5eb;
            --gold: #c89b3c;
            --gold-soft: #fdf8ec;
            --text: #1e293b;
            --muted: #64748b;
            --card-bg: #ffffff;
            --border: #e2e8f0;
        }
        * { box-sizing: border-box; }
        html { scroll-behavior: smooth; }
        body { font-family: system-ui, -apple-system, "Segoe UI", Roboto, sans-serif; margin: 0; background: #f8faf7; color: var(--text); line-height: 1.55; }

        /* Ruban visible UNIQUEMENT pour le poste Administrateur (VLAN 99) */
        .admin-ribbon { background: #1e293b; color: #fbbf24; padding: 0.5rem 2rem; font-size: 0.84rem; display: flex; justify-content: space-between; align-items: center; border-bottom: 2px solid var(--gold); }
        .admin-ribbon a { color: #fff; background: #d97706; padding: 0.28rem 0.75rem; border-radius: 5px; text-decoration: none; font-weight: 700; margin-left: 0.5rem; font-size: 0.8rem; }

        /* Navigation publique epuree */
        .navbar { background: var(--olive-dark); color: #fff; padding: 1rem 2rem; position: sticky; top: 0; z-index: 50; box-shadow: 0 2px 10px rgba(0,0,0,0.12); display: flex; justify-content: space-between; align-items: center; flex-wrap: wrap; gap: 1rem; }
        .brand { display: flex; align-items: center; gap: 0.75rem; text-decoration: none; color: #fff; }
        .brand-mark { width: 38px; height: 38px; border-radius: 50%; background: linear-gradient(135deg, var(--gold), #9a7020); display: flex; align-items: center; justify-content: center; font-weight: 900; font-size: 1.1rem; color: var(--olive-dark); }
        .brand-text strong { display: block; font-size: 1.15rem; letter-spacing: 0.3px; }
        .brand-text small { display: block; font-size: 0.75rem; color: #cbd5e1; }
        .nav-links { display: flex; gap: 1.4rem; flex-wrap: wrap; }
        .nav-links a { color: #e2e8f0; text-decoration: none; font-weight: 600; font-size: 0.92rem; transition: color 0.15s; }
        .nav-links a:hover { color: var(--gold); }

        /* Hero */
        .hero { background: linear-gradient(130deg, #163020 0%, #264e36 60%, #3a6b44 100%); color: #fff; padding: 3.6rem 2rem 3rem; position: relative; overflow: hidden; }
        .hero-inner { max-width: 1120px; margin: 0 auto; display: grid; grid-template-columns: 1.35fr 1fr; gap: 2rem; align-items: center; }
        .hero-tag { display: inline-block; background: rgba(200,155,60,0.22); border: 1px solid var(--gold); color: #fde68a; padding: 0.28rem 0.8rem; border-radius: 999px; font-size: 0.8rem; font-weight: 700; margin-bottom: 0.9rem; }
        .hero h1 { font-size: 2.35rem; line-height: 1.18; margin: 0 0 1rem; }
        .hero p { font-size: 1.03rem; color: #e2e8f0; margin: 0 0 1.6rem; max-width: 560px; }
        .hero-btns { display: flex; gap: 0.85rem; flex-wrap: wrap; }
        .btn-gold { background: var(--gold); color: #163020; padding: 0.72rem 1.35rem; border-radius: 7px; text-decoration: none; font-weight: 800; font-size: 0.95rem; border: none; cursor: pointer; }
        .btn-outline { background: transparent; color: #fff; border: 1.5px solid rgba(255,255,255,0.45); padding: 0.72rem 1.35rem; border-radius: 7px; text-decoration: none; font-weight: 700; font-size: 0.95rem; }

        /* KPI Box */
        .kpi-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 0.9rem; }
        .kpi-card { background: rgba(255,255,255,0.09); border: 1px solid rgba(255,255,255,0.16); border-radius: 12px; padding: 1.15rem; backdrop-filter: blur(4px); }
        .kpi-val { font-size: 1.7rem; font-weight: 800; color: #fde68a; display: block; }
        .kpi-lbl { font-size: 0.82rem; color: #cbd5e1; }

        /* Container */
        .container { max-width: 1120px; margin: 0 auto; padding: 2.5rem 1.5rem; }
        .section-head { display: flex; justify-content: space-between; align-items: end; flex-wrap: wrap; gap: 1rem; margin-bottom: 1.5rem; }
        .section-head h2 { margin: 0; font-size: 1.6rem; color: var(--olive-dark); }
        .section-head p { margin: 0.25rem 0 0; color: var(--muted); font-size: 0.95rem; }

        /* Filter bar */
        .filter-bar { background: var(--card-bg); border: 1px solid var(--border); border-radius: 10px; padding: 1rem 1.2rem; display: grid; grid-template-columns: 1.5fr 1fr 1fr auto; gap: 0.85rem; align-items: end; margin-bottom: 1.6rem; box-shadow: 0 2px 6px rgba(0,0,0,0.03); }
        .filter-bar label { display: block; font-size: 0.78rem; font-weight: 700; color: var(--muted); margin-bottom: 0.3rem; text-transform: uppercase; letter-spacing: 0.4px; }
        .filter-bar input, .filter-bar select { width: 100%; padding: 0.55rem 0.75rem; border: 1px solid #cbd5e1; border-radius: 6px; font-size: 0.92rem; background: #fff; }
        .btn-filter { background: var(--olive-main); color: #fff; border: none; padding: 0.6rem 1.2rem; border-radius: 6px; font-weight: 700; cursor: pointer; }
        .btn-reset { color: var(--muted); font-size: 0.85rem; text-decoration: none; margin-left: 0.5rem; }

        /* Product Cards */
        .lots-grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(320px, 1fr)); gap: 1.35rem; }
        .lot-card { background: var(--card-bg); border: 1px solid var(--border); border-radius: 12px; padding: 1.4rem; display: flex; flex-direction: column; justify-content: space-between; box-shadow: 0 3px 10px rgba(0,0,0,0.04); transition: transform 0.15s, box-shadow 0.15s; }
        .lot-card:hover { transform: translateY(-3px); box-shadow: 0 8px 20px rgba(22,48,32,0.09); }
        .lot-top { display: flex; justify-content: space-between; align-items: center; margin-bottom: 0.65rem; }
        .lot-code { font-family: monospace; font-size: 0.84rem; font-weight: 700; color: var(--olive-main); background: var(--olive-light); padding: 0.2rem 0.55rem; border-radius: 5px; }
        .status-pill { font-size: 0.76rem; font-weight: 700; padding: 0.22rem 0.65rem; border-radius: 999px; }
        .st-Conditionne { background: #dcfce7; color: #166534; }
        .st-En { background: #fef3c7; color: #92400e; }
        .st-Expedie { background: #e0f2fe; color: #075985; }
        .lot-title { font-size: 1.2rem; font-weight: 800; color: var(--olive-dark); margin: 0 0 0.35rem; }
        .grade-tag { display: inline-block; font-size: 0.78rem; color: #854d0e; background: var(--gold-soft); border: 1px solid #fde68a; padding: 0.15rem 0.55rem; border-radius: 4px; font-weight: 700; margin-bottom: 0.9rem; }
        .specs { border-top: 1px solid #f1f5f9; border-bottom: 1px solid #f1f5f9; padding: 0.75rem 0; margin-bottom: 1rem; font-size: 0.9rem; }
        .spec-row { display: flex; justify-content: space-between; padding: 0.22rem 0; }
        .spec-row span:first-child { color: var(--muted); }
        .spec-row strong { color: var(--text); }
        .acid-bar-bg { height: 6px; background: #e2e8f0; border-radius: 4px; overflow: hidden; margin-top: 0.35rem; }
        .acid-bar-fill { height: 100%; background: linear-gradient(90deg, #16a34a, #eab308); }
        .btn-trace { width: 100%; padding: 0.6rem; background: var(--olive-light); color: var(--olive-dark); border: 1px solid #bbf7d0; border-radius: 7px; font-weight: 700; cursor: pointer; font-size: 0.88rem; }
        .btn-trace:hover { background: #dcfce7; }

        /* Packaging & Export Simulator */
        .sim-box { background: #fff; border: 1px solid var(--border); border-radius: 12px; padding: 1.75rem; display: grid; grid-template-columns: 1.1fr 1fr; gap: 2rem; align-items: center; }
        .sim-result { background: var(--olive-dark); color: #fff; border-radius: 10px; padding: 1.5rem; }
        .sim-result h4 { margin: 0 0 0.8rem; color: #fde68a; font-size: 1.05rem; }
        .sim-line { display: flex; justify-content: space-between; padding: 0.45rem 0; border-bottom: 1px solid rgba(255,255,255,0.12); font-size: 0.93rem; }

        /* Quality & Sites pillars */
        .pillars { display: grid; grid-template-columns: repeat(auto-fit, minmax(240px, 1fr)); gap: 1.2rem; }
        .pillar { background: #fff; border: 1px solid var(--border); border-radius: 10px; padding: 1.35rem; }
        .pillar h3 { margin: 0 0 0.4rem; color: var(--olive-dark); font-size: 1.05rem; }
        .pillar p { margin: 0; color: var(--muted); font-size: 0.9rem; }

        /* Modal */
        .modal-backdrop { display: none; position: fixed; inset: 0; background: rgba(15,23,42,0.6); z-index: 100; align-items: center; justify-content: center; padding: 1rem; }
        .modal-backdrop.open { display: flex; }
        .modal { background: #fff; max-width: 520px; width: 100%; border-radius: 12px; padding: 1.75rem; box-shadow: 0 15px 35px rgba(0,0,0,0.25); border-top: 5px solid var(--gold); }
        .modal h3 { margin-top: 0; color: var(--olive-dark); }
        .modal-close { margin-top: 1.1rem; width: 100%; padding: 0.6rem; background: var(--olive-dark); color: #fff; border: none; border-radius: 6px; font-weight: 700; cursor: pointer; }

        footer { background: var(--olive-dark); color: #cbd5e1; padding: 2.2rem 1.5rem; margin-top: 2rem; font-size: 0.88rem; }
        .footer-inner { max-width: 1120px; margin: 0 auto; display: flex; justify-content: space-between; flex-wrap: wrap; gap: 1.5rem; }
        @media (max-width: 820px) {
            .hero-inner, .sim-box, .filter-bar { grid-template-columns: 1fr; }
        }
    </style>
</head>
<body>

<?php if ($is_admin): ?>
<div class="admin-ribbon">
    <span>Poste Administrateur IT détecté (VLAN 99 · <?= htmlspecialchars($client_ip) ?>)</span>
    <div>
        <a href="http://erp.sousse.byzacia.tn/">Panneau Admin ERP &amp; CRUD</a>
        <a href="http://erp.sousse.byzacia.tn/sql.php">Console SGBD Web</a>
        <a href="/direction/">Espace Direction</a>
    </div>
</div>
<?php endif; ?>

<nav class="navbar">
    <a class="brand" href="/">
        <span class="brand-mark">BA</span>
        <span class="brand-text">
            <strong>BYZACIA AGRO</strong>
            <small>Filiale Régionale de Sousse · Tunisie</small>
        </span>
    </a>
    <div class="nav-links">
        <a href="#catalogue">Catalogue des Récoltes</a>
        <a href="#simulateur">Simulateur Conditionnement</a>
        <a href="#qualite">Qualité &amp; Traçabilité</a>
        <a href="#reseau">Nos 4 Sites</a>
    </div>
</nav>

<section class="hero">
    <div class="hero-inner">
        <div>
            <span class="hero-tag">CAMPAGNE OLÉICOLE 2026–2027 · EXTRACTION À FROID</span>
            <h1>L'excellence de l'huile d'olive tunisienne, certifiée du moulin à l'export.</h1>
            <p>Depuis notre pôle commercial de Sousse, consultez en temps réel la disponibilité de nos cuvées Vierge Extra issues des terroirs du Sahel et du Nord tunisien, contrôlées lot par lot.</p>
            <div class="hero-btns">
                <a class="btn-gold" href="#catalogue">Explorer les lots disponibles</a>
                <a class="btn-outline" href="#simulateur">Estimer un conditionnement</a>
            </div>
        </div>
        <div class="kpi-grid">
            <div class="kpi-card">
                <span class="kpi-val"><?= number_format($stats['total_litres'], 0, ',', ' ') ?> L</span>
                <span class="kpi-lbl">Volume certifié en stock &amp; expédition</span>
            </div>
            <div class="kpi-card">
                <span class="kpi-val"><?= number_format($stats['avg_acidite'], 2, ',', ' ') ?> %</span>
                <span class="kpi-lbl">Acidité oléique moyenne (&lt; 0,8 % Vierge Extra)</span>
            </div>
            <div class="kpi-card">
                <span class="kpi-val"><?= $stats['total_lots'] ?> Cuvées</span>
                <span class="kpi-lbl">Lots tracés en base qualité Sousse</span>
            </div>
            <div class="kpi-card">
                <span class="kpi-val"><?= max(count($export_destinations), 2) ?> Pays</span>
                <span class="kpi-lbl">Destinations export actives (<?= htmlspecialchars(implode(', ', $export_destinations ?: ['France', 'Italie'])) ?>)</span>
            </div>
        </div>
    </div>
</section>

<section class="container" id="catalogue">
    <div class="section-head">
        <div>
            <h2>Catalogue en Direct des Lots Certifiés</h2>
            <p>Données synchronisées en temps réel avec le registre qualité de la filiale de Sousse.</p>
        </div>
        <div style="font-size:0.88rem;color:var(--muted);font-weight:600;">
            <?= count($lots) ?> lot(s) affiché(s)
        </div>
    </div>

    <form class="filter-bar" method="get" action="#catalogue">
        <div>
            <label for="q">Rechercher une variété ou un code lot</label>
            <input type="text" id="q" name="q" value="<?= htmlspecialchars($q_search) ?>" placeholder="Ex : Chemlali, Chetoui, LOT-2026...">
        </div>
        <div>
            <label for="statut">Disponibilité / Statut</label>
            <select id="statut" name="statut">
                <option value="">Tous les statuts</option>
                <option value="Conditionne" <?= $f_statut === 'Conditionne' ? 'selected' : '' ?>>Conditionné (Prêt livraison)</option>
                <option value="En cuve" <?= $f_statut === 'En cuve' ? 'selected' : '' ?>>En cuve inox (Vrac)</option>
                <option value="Expedie" <?= $f_statut === 'Expedie' ? 'selected' : '' ?>>Lot expédié</option>
            </select>
        </div>
        <div>
            <label for="tri">Trier par</label>
            <select id="tri" name="tri">
                <option value="recent" <?= $f_tri === 'recent' ? 'selected' : '' ?>>Récolte la plus récente</option>
                <option value="acidite" <?= $f_tri === 'acidite' ? 'selected' : '' ?>>Acidité la plus faible</option>
                <option value="volume" <?= $f_tri === 'volume' ? 'selected' : '' ?>>Volume le plus important</option>
            </select>
        </div>
        <div>
            <button type="submit" class="btn-filter">Filtrer</button>
            <?php if ($q_search !== '' || $f_statut !== '' || $f_tri !== 'recent'): ?>
                <a class="btn-reset" href="/#catalogue">Réinitialiser</a>
            <?php endif; ?>
        </div>
    </form>

    <?php if (!$db_ok): ?>
        <div style="background:#fef2f2;color:#991b1b;padding:1.25rem;border-radius:8px;border:1px solid #fecaca;">
            Le catalogue est temporairement en cours de maintenance. Veuillez réessayer dans quelques instants.
        </div>
    <?php elseif (empty($lots)): ?>
        <div style="background:#fff;padding:2rem;border-radius:10px;text-align:center;border:1px solid var(--border);">
            Aucun lot ne correspond à vos critères de recherche. <a href="/#catalogue">Afficher tous les lots</a>.
        </div>
    <?php else: ?>
        <div class="lots-grid">
            <?php foreach ($lots as $l):
                $acid_val = (float)$l['acidite'];
                $grade = $acid_val <= 0.35 ? 'Vierge Extra Premium (Cru d\'exception)' : 'Huile d\'Olive Vierge Extra Certifiée';
                $pct_bar = min(100, max(12, (int)round(($acid_val / 0.80) * 100)));
                $st_key = explode(' ', $l['statut'])[0];
            ?>
            <article class="lot-card">
                <div>
                    <div class="lot-top">
                        <span class="lot-code"><?= htmlspecialchars($l['code_lot']) ?></span>
                        <span class="status-pill st-<?= htmlspecialchars($st_key) ?>"><?= htmlspecialchars($l['statut']) ?></span>
                    </div>
                    <h3 class="lot-title"><?= htmlspecialchars($l['variete']) ?></h3>
                    <span class="grade-tag"><?= $grade ?></span>

                    <div class="specs">
                        <div class="spec-row">
                            <span>Taux d'acidité libre</span>
                            <strong><?= number_format($acid_val, 2, ',', ' ') ?> % (Norme &le; 0,80 %)</strong>
                        </div>
                        <div class="acid-bar-bg"><div class="acid-bar-fill" style="width:<?= $pct_bar ?>%;"></div></div>
                        <div class="spec-row" style="margin-top:0.5rem;">
                            <span>Volume du lot</span>
                            <strong><?= number_format((int)$l['volume_litres'], 0, ',', ' ') ?> Litres</strong>
                        </div>
                        <div class="spec-row">
                            <span>Date de trituration</span>
                            <strong><?= htmlspecialchars($l['date_production']) ?></strong>
                        </div>
                    </div>
                </div>
                <button type="button" class="btn-trace"
                    onclick="openTraceModal('<?= htmlspecialchars(addslashes($l['code_lot'])) ?>','<?= htmlspecialchars(addslashes($l['variete'])) ?>','<?= number_format($acid_val, 2, ',', ' ') ?>','<?= number_format((int)$l['volume_litres'], 0, ',', ' ') ?>','<?= htmlspecialchars($l['date_production']) ?>','<?= htmlspecialchars($l['statut']) ?>')">
                    Consulter le Certificat de Traçabilité
                </button>
            </article>
            <?php endforeach; ?>
        </div>
    <?php endif; ?>
</section>

<section class="container" id="simulateur">
    <div class="section-head">
        <div>
            <h2>Simulateur de Conditionnement &amp; Logistique Export</h2>
            <p>Estimez instantanément le nombre d'unités et le poids brut d'expédition pour vos commandes commerciales.</p>
        </div>
    </div>
    <div class="sim-box">
        <div>
            <div style="margin-bottom:1rem;">
                <label style="display:block;font-weight:700;margin-bottom:0.35rem;">1. Volume souhaité (en Litres)</label>
                <input type="number" id="sim_vol" value="1000" min="50" max="50000" step="50" oninput="updateSim()" style="width:100%;padding:0.6rem;border:1px solid #cbd5e1;border-radius:6px;font-size:1rem;">
            </div>
            <div style="margin-bottom:1rem;">
                <label style="display:block;font-weight:700;margin-bottom:0.35rem;">2. Format de conditionnement</label>
                <select id="sim_fmt" onchange="updateSim()" style="width:100%;padding:0.6rem;border:1px solid #cbd5e1;border-radius:6px;font-size:0.95rem;">
                    <option value="0.5">Bouteille verre teinté Dorica — 500 ml (Cartons de 12)</option>
                    <option value="1">Bouteille verre — 1 Litre (Cartons de 6)</option>
                    <option value="5">Bidon métallique export — 5 Litres</option>
                    <option value="200">Fût alimentaire scellé — 200 Litres</option>
                    <option value="1000">Conteneur citerne IBC — 1 000 Litres</option>
                </select>
            </div>
            <p style="font-size:0.85rem;color:var(--muted);margin:0;">Densité moyenne de l'huile d'olive à 20 °C : <code>0,916 kg / L</code>. Les expéditions maritimes sont préparées en coordination avec notre plateforme logistique de Bizerte.</p>
        </div>
        <div class="sim-result">
            <h4>Estimation Logistique Byzacia Agro</h4>
            <div class="sim-line"><span>Nombre d'unités à produire :</span> <strong id="res_units">2 000 unités</strong></div>
            <div class="sim-line"><span>Poids net d'huile :</span> <strong id="res_net">916 kg</strong></div>
            <div class="sim-line"><span>Poids brut estimé (emballé) :</span> <strong id="res_gross">1 420 kg</strong></div>
            <div class="sim-line" style="border-bottom:none;"><span>Palettes Europe (80×120) :</span> <strong id="res_pallets">2 palette(s)</strong></div>
        </div>
    </div>
</section>

<section class="container" id="qualite">
    <div class="section-head">
        <div>
            <h2>Nos Engagements Qualité &amp; Traçabilité</h2>
            <p>Chaque lot commercialisé par Sousse répond aux standards internationaux du Conseil Oléicole International (COI).</p>
        </div>
    </div>
    <div class="pillars">
        <div class="pillar">
            <h3>Extraction à Froid (&lt; 27 °C)</h3>
            <p>Trituration mécanique dans les 12 heures suivant la cueillette manuelle afin de préserver les polyphénols et arômes fruités.</p>
        </div>
        <div class="pillar">
            <h3>Contrôle Analytique Sfax</h3>
            <p>Mesure systématique du taux d'acidité oléique, de l'indice de peroxyde et de l'absorbance UV avant mise en cuve inox sous azote.</p>
        </div>
        <div class="pillar">
            <h3>Stockage &amp; Scellé Numérique</h3>
            <p>Identification unique de chaque cuvée dans le système central de Sousse garantissant une traçabilité ascendante et descendante complète.</p>
        </div>
    </div>
</section>

<section class="container" id="reseau" style="padding-top:0.5rem;">
    <div class="section-head">
        <div>
            <h2>Implantation Nationale du Groupe Byzacia Agro</h2>
            <p>Quatre pôles régionaux spécialisés au service de nos partenaires nationaux et internationaux.</p>
        </div>
    </div>
    <div class="pillars">
        <div class="pillar">
            <h3>Tunis — Siège Social</h3>
            <p>Direction générale, gouvernance du groupe et coordination administrative centrale.</p>
        </div>
        <div class="pillar" style="border-color:#86efac;background:#f0fdf4;">
            <h3>Sousse — Filiale Commerciale</h3>
            <p>Relation clients, gestion du catalogue des récoltes, contrats de vente et suivi des commandes export.</p>
        </div>
        <div class="pillar">
            <h3>Sfax — Pôle Production &amp; Qualité</h3>
            <p>Moulins d'extraction, laboratoires d'analyse physico-chimique et supervision industrielle continue.</p>
        </div>
        <div class="pillar">
            <h3>Bizerte — Plateforme Logistique</h3>
            <p>Entrepôts sous douane, mise sur palettes et expédition maritime vers l'Europe et l'international.</p>
        </div>
    </div>
</section>

<div class="modal-backdrop" id="traceModal" onclick="if(event.target===this)closeTraceModal()">
    <div class="modal">
        <h3 id="m_title">Certificat de Traçabilité</h3>
        <div class="specs" style="border-top:none;">
            <div class="spec-row"><span>Référence du lot :</span> <strong id="m_code"></strong></div>
            <div class="spec-row"><span>Variété botanique :</span> <strong id="m_var"></strong></div>
            <div class="spec-row"><span>Acidité libre mesurée :</span> <strong id="m_acid"></strong></div>
            <div class="spec-row"><span>Volume certifié :</span> <strong id="m_vol"></strong></div>
            <div class="spec-row"><span>Date de trituration :</span> <strong id="m_date"></strong></div>
            <div class="spec-row"><span>État logistique :</span> <strong id="m_statut"></strong></div>
            <div class="spec-row"><span>Procédé :</span> <strong>1re pression à froid (&lt; 27 °C) · ISO 22000</strong></div>
            <div class="spec-row"><span>Centre émetteur :</span> <strong>Byzacia Agro — Filiale de Sousse</strong></div>
        </div>
        <button type="button" class="modal-close" onclick="closeTraceModal()">Fermer la fiche</button>
    </div>
</div>

<footer>
    <div class="footer-inner">
        <div>
            <strong style="color:#fff;">Byzacia Agro — Filiale Régionale de Sousse</strong><br>
            Zone Industrielle Sidi Abdelhamid · 4061 Sousse, Tunisie<br>
            Contact commercial : <code>commercial@sousse.byzacia.tn</code>
        </div>
        <div style="text-align:right;">
            Portail officiel · Normes COI &amp; ISO 22000<br>
            &copy; 2026–2027 Groupe Byzacia Agro
        </div>
    </div>
</footer>

<script>
function updateSim() {
    var vol = Math.max(1, parseFloat(document.getElementById('sim_vol').value || '0'));
    var fmt = parseFloat(document.getElementById('sim_fmt').value || '1');
    var units = Math.ceil(vol / fmt);
    var netKg = Math.round(vol * 0.916);
    var packFactor = (fmt <= 1) ? 1.55 : (fmt <= 5 ? 1.08 : 1.06);
    var grossKg = Math.round(netKg * packFactor);
    var pallets = Math.max(1, Math.ceil(grossKg / 720));

    document.getElementById('res_units').textContent = units.toLocaleString('fr-FR') + ' unité(s)';
    document.getElementById('res_net').textContent = netKg.toLocaleString('fr-FR') + ' kg';
    document.getElementById('res_gross').textContent = grossKg.toLocaleString('fr-FR') + ' kg';
    document.getElementById('res_pallets').textContent = pallets + ' palette(s)';
}
function openTraceModal(code, variete, acid, vol, dt, st) {
    document.getElementById('m_title').textContent = 'Fiche Qualité — ' + code;
    document.getElementById('m_code').textContent = code;
    document.getElementById('m_var').textContent = variete;
    document.getElementById('m_acid').textContent = acid + ' % (Vierge Extra)';
    document.getElementById('m_vol').textContent = vol + ' Litres';
    document.getElementById('m_date').textContent = dt;
    document.getElementById('m_statut').textContent = st;
    document.getElementById('traceModal').classList.add('open');
}
function closeTraceModal() {
    document.getElementById('traceModal').classList.remove('open');
}
updateSim();
</script>
</body>
</html>
