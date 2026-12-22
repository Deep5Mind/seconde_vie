-- Seconde Vie (Groupe 6) : les 3 triggers (règles de gestion RG-13, RG-14, RG-16 et RG-29)

SET NAMES utf8mb4;
SET SESSION sql_mode = 'STRICT_ALL_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';

DELIMITER $$

-- RG-13 : une production entre dans la base au statut « brouillon » ou
-- « soumise » ; la validation ne peut intervenir qu'ensuite.
CREATE TRIGGER trg_production_avant_insertion
BEFORE INSERT ON production
FOR EACH ROW
BEGIN
  IF NEW.statut_validation NOT IN ('brouillon', 'soumise') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'RG-13 : une nouvelle production doit etre au statut brouillon ou soumise.';
  END IF;
END$$

-- RG-14 : seul un encadreur rattaché à la production (table encadrement)
-- peut prononcer sa validation ou son rejet. Pour un projet personnel, sans
-- aucun encadreur, c'est l'administrateur qui décide.
-- RG-29 : après validation, le titre et le résumé ne changent plus.
CREATE TRIGGER trg_production_avant_validation
BEFORE UPDATE ON production
FOR EACH ROW
BEGIN
  IF NEW.statut_validation IN ('validee', 'rejetee')
     AND (OLD.statut_validation <> NEW.statut_validation
          OR NOT (OLD.id_validateur <=> NEW.id_validateur)) THEN
    IF EXISTS (SELECT 1 FROM encadrement e WHERE e.id_production = NEW.id_production) THEN
      IF NOT EXISTS (SELECT 1
                       FROM encadrement e
                      WHERE e.id_production = NEW.id_production
                        AND e.id_encadreur  = NEW.id_validateur) THEN
        SIGNAL SQLSTATE '45000'
          SET MESSAGE_TEXT = 'RG-14 : le validateur doit encadrer cette production.';
      END IF;
    ELSEIF NOT EXISTS (SELECT 1
                         FROM compte c
                        WHERE c.id_encadreur = NEW.id_validateur
                          AND c.est_admin = 1) THEN
      SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'RG-14 : un projet sans encadreur est valide par un administrateur.';
    END IF;
  END IF;
  IF OLD.statut_validation = 'validee'
     AND (NEW.titre <> OLD.titre OR NEW.resume <> OLD.resume) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'RG-29 : le titre et le resume d une production validee ne changent plus.';
  END IF;
END$$

-- RG-16 : une production validée appartient au patrimoine archivé ;
-- elle ne peut pas être supprimée physiquement.
CREATE TRIGGER trg_production_avant_suppression
BEFORE DELETE ON production
FOR EACH ROW
BEGIN
  IF OLD.statut_validation = 'validee' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'RG-16 : une production validee est archivee et ne peut pas etre supprimee.';
  END IF;
END$$

DELIMITER ;
