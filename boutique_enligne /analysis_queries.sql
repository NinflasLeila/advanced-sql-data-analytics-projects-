

##  top_10 Clients 
SELECT 
    c.id_client,
    c.nom || ' ' || c.prenom AS client,
    c.pays,
    c.segment_client,
    COUNT(DISTINCT cmd.id_commande) AS nb_commandes,
    SUM(lc.montant_ligne) AS ca_total,
    ROUND(AVG(lc.montant_ligne), 2) AS panier_moyen,
    RANK() OVER (ORDER BY SUM(lc.montant_ligne) DESC) AS rang
FROM clients c
JOIN commandes cmd ON c.id_client = cmd.id_client
JOIN lignes_commandes lc ON cmd.id_commande = lc.id_commande
WHERE cmd.statut != 'Annulée'
GROUP BY c.id_client, c.nom, c.prenom, c.pays, c.segment_client
ORDER BY ca_total DESC
LIMIT 10;



##   Performance par catégorie de produits

WITH stats_produits AS (
    SELECT 
        p.categorie,
        COUNT(DISTINCT lc.id_commande) AS nb_ventes,
        SUM(lc.quantite) AS quantite_vendue,
        SUM(lc.montant_ligne) AS ca_total,
        SUM(lc.quantite * p.cout_achat) AS cout_total,
        SUM(lc.montant_ligne) - SUM(lc.quantite * p.cout_achat) AS marge_brute
    FROM produits p
    JOIN lignes_commandes lc ON p.id_produit = lc.id_produit
    JOIN commandes cmd ON lc.id_commande = cmd.id_commande
    WHERE cmd.statut != 'Annulée'
    GROUP BY p.categorie
)
SELECT 
    categorie,
    nb_ventes,
    quantite_vendue,
    ROUND(ca_total, 2) AS ca_total,
    ROUND(marge_brute, 2) AS marge_brute,
    ROUND((marge_brute / ca_total * 100), 2) AS taux_marge_pct,
    ROUND((ca_total / SUM(ca_total) OVER () * 100), 2) AS part_marche_pct
FROM stats_produits
ORDER BY ca_total DESC;


## Analyse géographique des_ventes

SELECT 
    c.pays,
    COUNT(DISTINCT c.id_client) AS nb_clients,
    COUNT(DISTINCT cmd.id_commande) AS nb_commandes,
    SUM(lc.montant_ligne) AS ca_total,
    ROUND(AVG(cmd.montant_total), 2) AS panier_moyen,
    ROUND(SUM(lc.montant_ligne) / COUNT(DISTINCT c.id_client), 2) AS ca_par_client
FROM clients c
JOIN commandes cmd ON c.id_client = cmd.id_client
JOIN lignes_commandes lc ON cmd.id_commande = lc.id_commande
WHERE cmd.statut != 'Annulée'
GROUP BY c.pays
ORDER BY ca_total DESC;



##  Analyse temporelle (tendances mensuelles)

SELECT 
    TO_CHAR(date_commande, 'YYYY-MM') AS mois,
    COUNT(DISTINCT id_commande) AS nb_commandes,
    SUM(montant_total) AS ca_mensuel,
    ROUND(AVG(montant_total), 2) AS panier_moyen,
    LAG(SUM(montant_total)) OVER (ORDER BY TO_CHAR(date_commande, 'YYYY-MM')) AS ca_mois_precedent,
    ROUND(
        ((SUM(montant_total) - LAG(SUM(montant_total)) OVER (ORDER BY TO_CHAR(date_commande, 'YYYY-MM'))) 
        / NULLIF(LAG(SUM(montant_total)) OVER (ORDER BY TO_CHAR(date_commande, 'YYYY-MM')), 0) * 100), 2
    ) AS croissance_pct
FROM commandes
WHERE statut != 'Annulée'
GROUP BY TO_CHAR(date_commande, 'YYYY-MM')
ORDER BY mois;




##  Analyse RFM (Recency, Frequency, Monetary)

WITH rfm_data AS (
    SELECT 
        c.id_client,
        c.nom || ' ' || c.prenom AS client,
        CURRENT_DATE - MAX(cmd.date_commande) AS recency_days,
        COUNT(DISTINCT cmd.id_commande) AS frequency,
        SUM(cmd.montant_total) AS monetary
    FROM clients c
    JOIN commandes cmd ON c.id_client = cmd.id_client
    WHERE cmd.statut != 'Annulée'
    GROUP BY c.id_client, c.nom, c.prenom
),
rfm_scores AS (
    SELECT 
        *,
        NTILE(5) OVER (ORDER BY recency_days) AS r_score,
        NTILE(5) OVER (ORDER BY frequency DESC) AS f_score,
        NTILE(5) OVER (ORDER BY monetary DESC) AS m_score
    FROM rfm_data
)
SELECT 
    id_client,
    client,
    recency_days,
    frequency,
    ROUND(monetary, 2) AS monetary,
    r_score,
    f_score,
    m_score,
    (r_score + f_score + m_score) AS rfm_total,
    CASE 
        WHEN (r_score + f_score + m_score) >= 13 THEN 'Champion'
        WHEN (r_score + f_score + m_score) >= 10 THEN 'Fidèle'
        WHEN (r_score + f_score + m_score) >= 7 THEN 'Potentiel'
        WHEN r_score <= 2 THEN 'À risque'
        ELSE 'À reconquérir'
    END AS segment_rfm
FROM rfm_scores
ORDER BY rfm_total DESC
LIMIT 20;


## Produits fréquemment achetés ensemble

SELECT 
    p1.nom_produit AS produit_1,
    p2.nom_produit AS produit_2,
    COUNT(*) AS nb_co_achats,
    ROUND(AVG(lc1.montant_ligne + lc2.montant_ligne), 2) AS panier_moyen
FROM lignes_commandes lc1
JOIN lignes_commandes lc2 ON lc1.id_commande = lc2.id_commande 
    AND lc1.id_produit < lc2.id_produit
JOIN produits p1 ON lc1.id_produit = p1.id_produit
JOIN produits p2 ON lc2.id_produit = p2.id_produit
GROUP BY p1.nom_produit, p2.nom_produit
HAVING COUNT(*) > 5
ORDER BY nb_co_achats DESC
LIMIT 10;

## KPIs et métriques clés 

-- Dashboard des KPIs principaux
SELECT 
    'Chiffre d''affaires total' AS kpi,
    ROUND(SUM(montant_total), 2)::TEXT AS valeur
FROM commandes WHERE statut != 'Annulée'

UNION ALL

SELECT 
    'Panier moyen',
    ROUND(AVG(montant_total), 2)::TEXT
FROM commandes WHERE statut != 'Annulée'

UNION ALL

SELECT 
    'Nombre de clients actifs',
    COUNT(DISTINCT id_client)::TEXT
FROM commandes WHERE statut != 'Annulée'

UNION ALL

SELECT 
    'Taux de conversion',
    ROUND((COUNT(*) FILTER (WHERE statut != 'Annulée')::NUMERIC / COUNT(*) * 100), 2)::TEXT || '%'
FROM commandes

UNION ALL

SELECT 
    'Produits les plus vendus',
    COUNT(DISTINCT id_produit)::TEXT
FROM lignes_commandes;



##  Vues matérialisées pour les rapports fréquents

CREATE MATERIALIZED VIEW mv_ventes_mensuelles AS
SELECT 
    TO_CHAR(date_commande, 'YYYY-MM') AS mois,
    COUNT(*) AS nb_commandes,
    SUM(montant_total) AS ca_total,
    AVG(montant_total) AS panier_moyen
FROM commandes
WHERE statut != 'Annulée'
GROUP BY TO_CHAR(date_commande, 'YYYY-MM');

-- Rafraîchir la vue
REFRESH MATERIALIZED VIEW mv_ventes_mensuelles;



## Fonction pour calculer la lifetime_value

CREATE OR REPLACE FUNCTION calculer_ltv(p_id_client INT)
RETURNS DECIMAL(10,2) AS $$
DECLARE
    ltv DECIMAL(10,2);
BEGIN
    SELECT COALESCE(SUM(montant_total), 0)
    INTO ltv
    FROM commandes
    WHERE id_client = p_id_client AND statut != 'Annulée';
    
    RETURN ltv;
END;
$$ LANGUAGE plpgsql;

-- Utilisation
SELECT nom, calculer_ltv(id_client) AS lifetime_value
FROM clients
ORDER BY lifetime_value DESC
LIMIT 10;

