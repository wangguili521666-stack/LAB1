CREATE TABLE IF NOT EXISTS deleted_resources (
  resource_type ENUM('CLASSROOM','SEAT') NOT NULL,
  resource_id BIGINT NOT NULL,
  deleted_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (resource_type, resource_id)
) ENGINE=InnoDB;
