-- ============================================================
-- Lab 5 : Agrégation, groupements et analyses (MySQL 8.0)
-- Base : bibliotheque_lab5
-- ============================================================

-- ------------------------------------------------------------
-- Étape 2 : Rappel du schéma de données
-- ------------------------------------------------------------
CREATE DATABASE IF NOT EXISTS bibliotheque_lab5;
USE bibliotheque_lab5;

CREATE TABLE IF NOT EXISTS AUTEUR (
  id INT PRIMARY KEY,
  nom VARCHAR(100)
);

CREATE TABLE IF NOT EXISTS OUVRAGE (
  id INT PRIMARY KEY,
  titre VARCHAR(200),
  disponible BOOLEAN,
  annee_publication INT
);

CREATE TABLE IF NOT EXISTS AUTEUR_OUVRAGE (
  id_auteur INT,
  id_ouvrage INT
);

CREATE TABLE IF NOT EXISTS MEMBRE (
  id INT PRIMARY KEY,
  nom VARCHAR(100),
  date_inscription DATE
);

CREATE TABLE IF NOT EXISTS EMPRUNT (
  id INT PRIMARY KEY,
  id_membre INT,
  id_ouvrage INT,
  date_emprunt DATE,
  date_retour DATE
);

-- Données d'exemple du lab
-- (les données supplémentaires : 20 ouvrages, 10 membres, 50 emprunts,
--  ont été chargées au préalable dans la base)
INSERT IGNORE INTO AUTEUR (id, nom) VALUES (1, 'Victor Hugo'), (2, 'Jules Verne');

INSERT IGNORE INTO OUVRAGE (id, titre, disponible, annee_publication) VALUES
(1, 'Les Misérables', TRUE, 1862),
(2, 'Le Tour du monde en 80 jours', FALSE, 1873);

INSERT IGNORE INTO EMPRUNT (id, id_membre, id_ouvrage, date_emprunt, date_retour) VALUES
(1, 101, 1, '2023-01-15', '2023-02-15'),
(2, 102, 2, '2023-01-20', NULL);

-- Vérification du jeu de données (attendu : 20 / 10 / 50)
SELECT (SELECT COUNT(*) FROM OUVRAGE) AS ouvrages,
       (SELECT COUNT(*) FROM MEMBRE) AS membres,
       (SELECT COUNT(*) FROM EMPRUNT) AS emprunts;


-- ------------------------------------------------------------
-- Étape 3 : Les fonctions d'agrégation de base
-- ------------------------------------------------------------
-- COUNT : compte tous les emprunts
SELECT COUNT(*) AS total_emprunts FROM EMPRUNT;

-- COUNT(colonne) : uniquement les emprunts avec une date de retour non nulle
SELECT COUNT(date_retour) AS emprunts_retournes FROM EMPRUNT;

-- SUM : somme des durées d'emprunt (en jours)
SELECT SUM(DATEDIFF(date_retour, date_emprunt)) AS total_jours_emprunt FROM EMPRUNT;

-- AVG : année moyenne de publication des ouvrages
SELECT AVG(annee_publication) AS annee_moyenne FROM OUVRAGE;

-- MIN et MAX : année minimale et maximale de publication
SELECT MIN(annee_publication) AS annee_min, MAX(annee_publication) AS annee_max
FROM OUVRAGE;


-- ------------------------------------------------------------
-- Étape 4 : La clause GROUP BY
-- ------------------------------------------------------------
-- Nombre d'ouvrages par auteur
SELECT a.nom AS auteur, COUNT(o.id) AS nombre_ouvrages
FROM AUTEUR a
JOIN AUTEUR_OUVRAGE ao ON a.id = ao.id_auteur
JOIN OUVRAGE o ON ao.id_ouvrage = o.id
GROUP BY a.nom
ORDER BY nombre_ouvrages DESC;


-- ------------------------------------------------------------
-- Étape 5 : Filtrer les groupes avec HAVING
-- ------------------------------------------------------------
-- Auteurs ayant écrit plus de 2 ouvrages
SELECT a.nom AS auteur, COUNT(o.id) AS nombre_ouvrages
FROM AUTEUR a
JOIN AUTEUR_OUVRAGE ao ON a.id = ao.id_auteur
JOIN OUVRAGE o ON ao.id_ouvrage = o.id
GROUP BY a.nom
HAVING COUNT(o.id) > 2
ORDER BY nombre_ouvrages DESC;

-- Combinaison WHERE et HAVING
SELECT m.nom AS membre, COUNT(e.id) AS nb_emprunts
FROM MEMBRE m
JOIN EMPRUNT e ON m.id = e.id_membre
JOIN OUVRAGE o ON e.id_ouvrage = o.id
WHERE o.disponible = TRUE
GROUP BY m.nom
HAVING COUNT(e.id) > 3;


-- ------------------------------------------------------------
-- Étape 6 : Agrégations avec jointures complexes
-- ------------------------------------------------------------
-- Rapport d'activité mensuelle
SELECT
  EXTRACT(YEAR FROM e.date_emprunt) AS annee,
  EXTRACT(MONTH FROM e.date_emprunt) AS mois,
  COUNT(*) AS nb_emprunts
FROM EMPRUNT e
GROUP BY
  EXTRACT(YEAR FROM e.date_emprunt),
  EXTRACT(MONTH FROM e.date_emprunt)
ORDER BY annee, mois;

-- Ajout de la colonne categorie (absente du schéma d'origine)
ALTER TABLE OUVRAGE ADD COLUMN categorie VARCHAR(50);

UPDATE OUVRAGE
SET categorie = CASE
  WHEN id MOD 3 = 0 THEN 'Roman'
  WHEN id MOD 3 = 1 THEN 'Science-Fiction'
  ELSE 'Histoire'
END;

-- Taux de disponibilité par catégorie d'ouvrage
SELECT
  o.categorie,
  COUNT(*) AS total_ouvrages,
  SUM(CASE WHEN o.disponible THEN 1 ELSE 0 END) AS disponibles,
  ROUND(SUM(CASE WHEN o.disponible THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS taux_disponibilite
FROM OUVRAGE o
GROUP BY o.categorie
ORDER BY taux_disponibilite DESC;

-- Utilisation de CASE dans les agrégations (par membre)
SELECT
  m.nom AS membre,
  SUM(CASE WHEN e.date_retour IS NULL THEN 1 ELSE 0 END) AS emprunts_en_cours,
  SUM(CASE WHEN e.date_retour IS NOT NULL THEN 1 ELSE 0 END) AS emprunts_retournes
FROM MEMBRE m
JOIN EMPRUNT e ON m.id = e.id_membre
GROUP BY m.nom;


-- ------------------------------------------------------------
-- Étape 7 : Sous-requêtes et agrégations
-- ------------------------------------------------------------
-- Ouvrages empruntés plus souvent que la moyenne
SELECT
  o.titre,
  COUNT(e.id) AS nb_emprunts
FROM OUVRAGE o
JOIN EMPRUNT e ON o.id = e.id_ouvrage
GROUP BY o.titre
HAVING COUNT(e.id) > (
  SELECT AVG(nb) FROM (
    SELECT COUNT(*) AS nb
    FROM EMPRUNT
    GROUP BY id_ouvrage
  ) AS stats
);

-- Membres dont le nombre d'emprunts est supérieur à la moyenne globale
SELECT
  m.nom,
  COUNT(e.id) AS nb_emprunts
FROM MEMBRE m
JOIN EMPRUNT e ON m.id = e.id_membre
GROUP BY m.nom
HAVING COUNT(e.id) > (
  SELECT COUNT(*) / COUNT(DISTINCT id_membre)
  FROM EMPRUNT
);

-- CTE (Common Table Expressions) pour la lisibilité
WITH stats_emprunts AS (
  SELECT
    id_ouvrage,
    COUNT(*) AS nb_emprunts
  FROM EMPRUNT
  GROUP BY id_ouvrage
)
SELECT
  o.titre,
  s.nb_emprunts
FROM stats_emprunts s
JOIN OUVRAGE o ON s.id_ouvrage = o.id
WHERE s.nb_emprunts > (SELECT AVG(nb_emprunts) FROM stats_emprunts)
ORDER BY s.nb_emprunts DESC;


-- ------------------------------------------------------------
-- Étape 8 : Fonctions d'agrégation avancées
-- ------------------------------------------------------------
-- COUNT(DISTINCT) : nombre de membres ayant emprunté
SELECT COUNT(DISTINCT id_membre) AS nb_membres_actifs
FROM EMPRUNT;

-- SUM et AVG avec conditions (via CASE)
SELECT
  EXTRACT(YEAR FROM date_emprunt) AS annee,
  SUM(CASE WHEN date_retour IS NULL THEN 1 ELSE 0 END) AS non_retournes,
  AVG(CASE WHEN date_retour IS NOT NULL
           THEN DATEDIFF(date_retour, date_emprunt)
           ELSE NULL END) AS duree_moyenne_retour
FROM EMPRUNT
GROUP BY EXTRACT(YEAR FROM date_emprunt);

-- MIN et MAX sur des dates
SELECT
  MIN(date_emprunt) AS premier_emprunt,
  MAX(date_emprunt) AS dernier_emprunt,
  DATEDIFF(MAX(date_emprunt), MIN(date_emprunt)) AS duree_activite_jours
FROM EMPRUNT;

-- GROUPING SETS (non supporté par MySQL : équivalent avec UNION ALL)
SELECT categorie, NULL AS annee_publication, COUNT(*) AS nb_ouvrages
FROM OUVRAGE GROUP BY categorie
UNION ALL
SELECT NULL, annee_publication, COUNT(*)
FROM OUVRAGE GROUP BY annee_publication
UNION ALL
SELECT categorie, annee_publication, COUNT(*)
FROM OUVRAGE GROUP BY categorie, annee_publication
UNION ALL
SELECT NULL, NULL, COUNT(*)
FROM OUVRAGE;


-- ------------------------------------------------------------
-- Étape 9 : Exercice - Rapport mensuel d'activité (année 2023)
-- ------------------------------------------------------------
-- Étape 2 : requête principale
SELECT
  EXTRACT(YEAR FROM e.date_emprunt) AS annee,
  EXTRACT(MONTH FROM e.date_emprunt) AS mois,
  COUNT(*) AS nb_emprunts,
  COUNT(e.date_retour) AS nb_retours
FROM EMPRUNT e
WHERE EXTRACT(YEAR FROM e.date_emprunt) = 2023
GROUP BY
  EXTRACT(YEAR FROM e.date_emprunt),
  EXTRACT(MONTH FROM e.date_emprunt)
ORDER BY annee, mois;

-- Étape 3 : ajout du taux de disponibilité (CTE + CROSS JOIN)
WITH disponibilite AS (
  SELECT
    COUNT(*) AS total_ouvrages,
    SUM(CASE WHEN disponible THEN 1 ELSE 0 END) AS nb_disponibles
  FROM OUVRAGE
)
SELECT
  EXTRACT(YEAR FROM e.date_emprunt) AS annee,
  EXTRACT(MONTH FROM e.date_emprunt) AS mois,
  COUNT(*) AS nb_emprunts,
  COUNT(e.date_retour) AS nb_retours,
  d.total_ouvrages,
  d.nb_disponibles,
  ROUND(d.nb_disponibles * 100.0 / d.total_ouvrages, 2) AS taux_disponibilite
FROM EMPRUNT e
CROSS JOIN disponibilite d
WHERE EXTRACT(YEAR FROM e.date_emprunt) = 2023
GROUP BY
  EXTRACT(YEAR FROM e.date_emprunt),
  EXTRACT(MONTH FROM e.date_emprunt),
  d.total_ouvrages,
  d.nb_disponibles
ORDER BY annee, mois;


-- ------------------------------------------------------------
-- Étape 10 : Exercice - Analyse des membres les plus actifs
-- (INTERVAL 12 MONTH : syntaxe MySQL)
-- ------------------------------------------------------------
-- Étape 1 : filtrer sur la période (12 derniers mois)
SELECT
  m.nom AS membre,
  COUNT(e.id) AS nb_emprunts,
  SUM(CASE WHEN e.date_retour IS NOT NULL THEN 1 ELSE 0 END) AS nb_retours
FROM MEMBRE m
JOIN EMPRUNT e ON m.id = e.id_membre
WHERE e.date_emprunt >= CURRENT_DATE - INTERVAL 12 MONTH
GROUP BY m.nom;

-- Étape 2 : calculer le taux de retour
SELECT
  m.nom AS membre,
  COUNT(e.id) AS nb_emprunts,
  SUM(CASE WHEN e.date_retour IS NOT NULL THEN 1 ELSE 0 END) AS nb_retours,
  ROUND(
    SUM(CASE WHEN e.date_retour IS NOT NULL THEN 1 ELSE 0 END) * 100.0 / COUNT(e.id),
    2
  ) AS taux_retour
FROM MEMBRE m
JOIN EMPRUNT e ON m.id = e.id_membre
WHERE e.date_emprunt >= CURRENT_DATE - INTERVAL 12 MONTH
GROUP BY m.nom
HAVING COUNT(e.id) > 0;

-- Étape 3 : limiter à 10 et trier
SELECT
  m.nom AS membre,
  COUNT(e.id) AS nb_emprunts,
  SUM(CASE WHEN e.date_retour IS NOT NULL THEN 1 ELSE 0 END) AS nb_retours,
  ROUND(
    SUM(CASE WHEN e.date_retour IS NOT NULL THEN 1 ELSE 0 END) * 100.0 / COUNT(e.id),
    2
  ) AS taux_retour
FROM MEMBRE m
JOIN EMPRUNT e ON m.id = e.id_membre
WHERE e.date_emprunt >= CURRENT_DATE - INTERVAL 12 MONTH
GROUP BY m.nom
HAVING COUNT(e.id) > 0
ORDER BY nb_emprunts DESC
LIMIT 10;

-- Variante : exclure les membres avec un taux de retour inférieur à 50 %
SELECT
  m.nom AS membre,
  COUNT(e.id) AS nb_emprunts,
  ROUND(
    SUM(CASE WHEN e.date_retour IS NOT NULL THEN 1 ELSE 0 END) * 100.0 / COUNT(e.id),
    2
  ) AS taux_retour
FROM MEMBRE m
JOIN EMPRUNT e ON m.id = e.id_membre
WHERE e.date_emprunt >= CURRENT_DATE - INTERVAL 12 MONTH
GROUP BY m.nom
HAVING COUNT(e.id) > 0
   AND SUM(CASE WHEN e.date_retour IS NOT NULL THEN 1 ELSE 0 END) * 100.0 / COUNT(e.id) >= 50
ORDER BY nb_emprunts DESC
LIMIT 10;

-- Test avec une date de référence correspondant aux données (2023)
SELECT
  m.nom AS membre,
  COUNT(e.id) AS nb_emprunts,
  SUM(CASE WHEN e.date_retour IS NOT NULL THEN 1 ELSE 0 END) AS nb_retours,
  ROUND(
    SUM(CASE WHEN e.date_retour IS NOT NULL THEN 1 ELSE 0 END) * 100.0 / COUNT(e.id),
    2
  ) AS taux_retour
FROM MEMBRE m
JOIN EMPRUNT e ON m.id = e.id_membre
WHERE e.date_emprunt >= '2023-09-30' - INTERVAL 12 MONTH
GROUP BY m.nom
HAVING COUNT(e.id) > 0
ORDER BY nb_emprunts DESC
LIMIT 10;


-- ------------------------------------------------------------
-- Étape 11 : Optimisation des requêtes d'agrégation
-- ------------------------------------------------------------
-- 1. Indexation stratégique
CREATE INDEX idx_emprunt_date ON EMPRUNT(date_emprunt);
CREATE INDEX idx_emprunt_membre_date ON EMPRUNT(id_membre, date_emprunt);

-- 2. Éviter les fonctions sur les colonnes indexées
-- Moins performant : fonction sur la colonne
SELECT COUNT(*) FROM EMPRUNT
WHERE EXTRACT(YEAR FROM date_emprunt) = 2023;

-- Plus performant : plage de dates
SELECT COUNT(*) FROM EMPRUNT
WHERE date_emprunt >= '2023-01-01' AND date_emprunt < '2024-01-01';

-- 3. Utiliser EXPLAIN ANALYZE
EXPLAIN ANALYZE
SELECT m.nom, COUNT(e.id)
FROM MEMBRE m
JOIN EMPRUNT e ON m.id = e.id_membre
GROUP BY m.nom;

-- 4. Agrégations partielles (DATE() au lieu de ::DATE, syntaxe MySQL)
WITH agr_jour AS (
  SELECT DATE(date_emprunt) AS jour, COUNT(*) AS nb
  FROM EMPRUNT
  GROUP BY DATE(date_emprunt)
)
SELECT EXTRACT(MONTH FROM jour) AS mois, SUM(nb) AS total
FROM agr_jour
GROUP BY EXTRACT(MONTH FROM jour);


-- ------------------------------------------------------------
-- Étape 12 : Gestion des valeurs NULL dans les agrégations
-- ------------------------------------------------------------
-- Impact des NULL sur la moyenne
DROP TABLE IF EXISTS test_null;
CREATE TABLE test_null (valeur INT);
INSERT INTO test_null VALUES (10), (20), (NULL), (30);

SELECT
  COUNT(*) AS total_lignes,
  COUNT(valeur) AS non_null,
  AVG(valeur) AS moyenne,
  SUM(valeur) AS somme
FROM test_null;

-- Utiliser COALESCE pour remplacer les NULL par 0 dans une somme
SELECT SUM(COALESCE(valeur, 0)) AS somme_sure
FROM test_null;

-- Exemple réel : durée moyenne d'emprunt (on exclut les emprunts en cours)
SELECT
  AVG(CASE WHEN date_retour IS NOT NULL
           THEN DATEDIFF(date_retour, date_emprunt)
           ELSE NULL END) AS duree_moyenne
FROM EMPRUNT;