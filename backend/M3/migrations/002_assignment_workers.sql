CREATE TABLE IF NOT EXISTS repair_assignment_workers (
  progress_id BIGINT PRIMARY KEY,
  worker_id BIGINT NOT NULL,
  username VARCHAR(50) NOT NULL,
  nickname VARCHAR(50),
  FOREIGN KEY (progress_id) REFERENCES repair_progress(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
