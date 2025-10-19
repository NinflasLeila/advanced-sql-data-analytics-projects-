-- =====================================================
-- CRÉATION DE LA BASE DE DONNÉES
-- =====================================================
CREATE DATABASE ecommerce_analytics;
\c ecommerce_analytics;

-- =====================================================
-- TABLE: clients
-- =====================================================
CREATE TABLE clients (
    id_client SERIAL PRIMARY KEY,
    nom VARCHAR(100) NOT NULL,
    prenom VARCHAR(100),
    email VARCHAR(150) UNIQUE,
    pays VARCHAR(50) NOT NULL,
    ville VARCHAR(100),
    date_inscription DATE DEFAULT CURRENT_DATE,
    segment_client VARCHAR(20) CHECK (segment_client IN ('Premium', 'Standard', 'Bronze')),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Index pour optimiser les recherches par pays
CREATE INDEX idx_clients_pays ON clients(pays);
CREATE INDEX idx_clients_segment ON clients(segment_client);

-- =====================================================
-- TABLE: produits
-- =====================================================
CREATE TABLE produits (
    id_produit SERIAL PRIMARY KEY,
    nom_produit VARCHAR(150) NOT NULL,
    categorie VARCHAR(50) NOT NULL,
    sous_categorie VARCHAR(50),
    prix_unitaire DECIMAL(10,2) NOT NULL CHECK (prix_unitaire > 0),
    cout_achat DECIMAL(10,2),
    stock_disponible INT DEFAULT 0,
    actif BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Index pour optimiser les filtres par catégorie
CREATE INDEX idx_produits_categorie ON produits(categorie);
CREATE INDEX idx_produits_prix ON produits(prix_unitaire);

-- =====================================================
-- TABLE: commandes
-- =====================================================
CREATE TABLE commandes (
    id_commande SERIAL PRIMARY KEY,
    id_client INT NOT NULL REFERENCES clients(id_client) ON DELETE CASCADE,
    date_commande DATE NOT NULL DEFAULT CURRENT_DATE,
    statut VARCHAR(20) DEFAULT 'En cours' CHECK (statut IN ('En cours', 'Expédiée', 'Livrée', 'Annulée')),
    montant_total DECIMAL(10,2),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Index pour optimiser les jointures et les recherches temporelles
CREATE INDEX idx_commandes_client ON commandes(id_client);
CREATE INDEX idx_commandes_date ON commandes(date_commande);

-- =====================================================
-- TABLE: lignes_commandes (normalisation)
-- =====================================================
CREATE TABLE lignes_commandes (
    id_ligne SERIAL PRIMARY KEY,
    id_commande INT NOT NULL REFERENCES commandes(id_commande) ON DELETE CASCADE,
    id_produit INT NOT NULL REFERENCES produits(id_produit),
    quantite INT NOT NULL CHECK (quantite > 0),
    prix_unitaire DECIMAL(10,2) NOT NULL,
    montant_ligne DECIMAL(10,2) GENERATED ALWAYS AS (quantite * prix_unitaire) STORED
);

CREATE INDEX idx_lignes_commande ON lignes_commandes(id_commande);
CREATE INDEX idx_lignes_produit ON lignes_commandes(id_produit);



-- =====================================================
-- INSERTION: 50 Clients
-- =====================================================
INSERT INTO clients (nom, prenom, email, pays, ville, segment_client, date_inscription)
SELECT 
    'Client_' || i,
    'Prenom_' || i,
    'client' || i || '@email.com',
    CASE 
        WHEN i % 5 = 0 THEN 'Maroc'
        WHEN i % 5 = 1 THEN 'France'
        WHEN i % 5 = 2 THEN 'Espagne'
        WHEN i % 5 = 3 THEN 'Belgique'
        ELSE 'Allemagne'
    END,
    CASE 
        WHEN i % 5 = 0 THEN 'Casablanca'
        WHEN i % 5 = 1 THEN 'Paris'
        WHEN i % 5 = 2 THEN 'Madrid'
        WHEN i % 5 = 3 THEN 'Bruxelles'
        ELSE 'Berlin'
    END,
    CASE 
        WHEN i % 10 < 2 THEN 'Premium'
        WHEN i % 10 < 7 THEN 'Standard'
        ELSE 'Bronze'
    END,
    DATE '2024-01-01' + (random() * 270)::INT
FROM generate_series(1, 50) AS s(i);



-- =====================================================
-- INSERTION: 30 Produits
-- =====================================================
INSERT INTO produits (nom_produit, categorie, sous_categorie, prix_unitaire, cout_achat, stock_disponible)
SELECT 
    'Produit_' || i,
    CASE 
        WHEN i % 5 = 0 THEN 'Électronique'
        WHEN i % 5 = 1 THEN 'Accessoires'
        WHEN i % 5 = 2 THEN 'Téléphonie'
        WHEN i % 5 = 3 THEN 'Audio/Vidéo'
        ELSE 'Maison & Bureau'
    END,
    CASE 
        WHEN i % 3 = 0 THEN 'Premium'
        WHEN i % 3 = 1 THEN 'Standard'
        ELSE 'Économique'
    END,
    (50 + random() * 950)::DECIMAL(10,2),
    (30 + random() * 500)::DECIMAL(10,2),
    (10 + random() * 200)::INT
FROM generate_series(1, 30) AS s(i);




-- =====================================================
-- INSERTION: 50 Commandes
-- =====================================================
WITH commandes_temp AS (
    INSERT INTO commandes (id_client, date_commande, statut)
    SELECT 
        (1 + random() * 49)::INT,
        DATE '2024-01-01' + (random() * 270)::INT,
        CASE 
            WHEN random() < 0.7 THEN 'Livrée'
            WHEN random() < 0.9 THEN 'Expédiée'
            WHEN random() < 0.95 THEN 'En cours'
            ELSE 'Annulée'
        END
    FROM generate_series(1, 50)
    RETURNING id_commande
)

-- Insertion des lignes de commandes (1-3 produits par commande)
INSERT INTO lignes_commandes (id_commande, id_produit, quantite, prix_unitaire)
SELECT 
    c.id_commande,
    (1 + random() * 29)::INT,
    (1 + random() * 5)::INT,
    (SELECT prix_unitaire FROM produits WHERE id_produit = (1 + random() * 29)::INT LIMIT 1)
FROM commandes_temp c
CROSS JOIN generate_series(1, (1 + random() * 2)::INT);

-- Mise à jour du montant total des commandes
UPDATE commandes c
SET montant_total = (
    SELECT COALESCE(SUM(montant_ligne), 0)
    FROM lignes_commandes lc
    WHERE lc.id_commande = c.id_commande
);

