CREATE TABLE IF NOT EXISTS contatos (
  id    INT AUTO_INCREMENT PRIMARY KEY,
  nome  VARCHAR(120) NOT NULL,
  email VARCHAR(120) NOT NULL
);
INSERT INTO contatos (nome, email) VALUES
  ('Aluno FIAP', 'RM565225@fiap.com.br'),
  ('Aluno Dorivaldo', 'Dorivaldocordeiro@fiap.com.br');
