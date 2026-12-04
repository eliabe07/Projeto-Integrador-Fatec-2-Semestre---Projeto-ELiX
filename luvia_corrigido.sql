-- LUVIA v2.1 - restauracao do backup de 30/11/2026
-- Estrutura original do projeto + todos os registros do arquivo luvia.sql.
-- Importar em um banco luvia vazio. Nao apaga bancos existentes.
-- MySQL 8 / MariaDB (XAMPP).

SET @LUVIA_OLD_SQL_MODE = @@SESSION.sql_mode;
SET SESSION sql_mode = 'NO_AUTO_VALUE_ON_ZERO,STRICT_TRANS_TABLES,NO_ENGINE_SUBSTITUTION';
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;  -- garante os acentos corretos ao importar

CREATE DATABASE IF NOT EXISTS luvia CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE luvia;

-- =====================================================================
-- 1. TABELAS
-- =====================================================================

-- USUARIOS: login do sistema. Existe um único perfil: a mentora, que
-- também é a administradora do sistema.
CREATE TABLE usuarios (
    id          INT AUTO_INCREMENT PRIMARY KEY,
    nome        VARCHAR(120) NOT NULL,
    email       VARCHAR(160) NOT NULL UNIQUE,
    senha_hash  VARCHAR(255) NOT NULL,
    perfil      ENUM('mentora_admin') NOT NULL DEFAULT 'mentora_admin',
    ativo       TINYINT(1)   NOT NULL DEFAULT 1,
    criado_em   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- LOGS_ACESSO: auditoria de login e ações importantes (RF03).
CREATE TABLE logs_acesso (
    id          INT AUTO_INCREMENT PRIMARY KEY,
    usuario_id  INT NULL,
    acao        VARCHAR(80)  NOT NULL,          -- ex.: 'login', 'logout', 'cancelou_aula'
    detalhe     VARCHAR(255) NULL,
    criado_em   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_log_usuario FOREIGN KEY (usuario_id) REFERENCES usuarios(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- CURSOS: modelos de curso oferecidos pela mentora (RF18).
CREATE TABLE cursos (
    id                     INT AUTO_INCREMENT PRIMARY KEY,
    nome                   VARCHAR(120) NOT NULL UNIQUE,
    modalidade             ENUM('online','gravada','hibrida','individual','sprint','corporativo','presencial') NOT NULL,
    aulas_online_semana    TINYINT NOT NULL DEFAULT 0,   -- encontros ao vivo por semana
    aulas_gravadas_semana  TINYINT NOT NULL DEFAULT 0,   -- videoaulas liberadas por semana
    duracao_semanas        TINYINT NOT NULL DEFAULT 12,
    descricao              VARCHAR(500) NULL,
    valor                  DECIMAL(10,2) NULL,           -- valor do curso (R$ 2.000 a R$ 25.000)
    modelo                 TINYINT(1) NOT NULL DEFAULT 0, -- 1 = curso pré-configurado (base para novos)
    ativo                  TINYINT(1) NOT NULL DEFAULT 1,
    CONSTRAINT ck_curso_aulas CHECK (aulas_online_semana + aulas_gravadas_semana > 0),
    CONSTRAINT ck_curso_valor CHECK (valor IS NULL OR valor BETWEEN 2000 AND 25000)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- CURSO_MODULOS: fases do curso, seguindo os pilares do método (Cenário,
-- Essência, Nicho, Atuação, Ensaio geral e Estreia).
CREATE TABLE curso_modulos (
    id            INT AUTO_INCREMENT PRIMARY KEY,
    curso_id      INT NOT NULL,
    ordem         TINYINT NOT NULL,
    titulo        VARCHAR(160) NOT NULL,
    pilar         VARCHAR(40)  NOT NULL,
    semana_inicio TINYINT NOT NULL,
    semana_fim    TINYINT NOT NULL,
    objetivo      VARCHAR(255) NULL,
    CONSTRAINT fk_modulo_curso FOREIGN KEY (curso_id) REFERENCES cursos(id),
    CONSTRAINT uq_modulo UNIQUE (curso_id, ordem)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- CURSO_AULAS_MODELO: as aulas de cada semana do curso (lista do curso).
-- Uma semana pode ter várias aulas, ao vivo e gravadas (tipo + ordem na semana).
CREATE TABLE curso_aulas_modelo (
    id          INT AUTO_INCREMENT PRIMARY KEY,
    curso_id    INT NOT NULL,
    modulo_id   INT NOT NULL,
    semana      TINYINT NOT NULL,
    tipo        ENUM('ao_vivo','gravada') NOT NULL DEFAULT 'ao_vivo',
    ordem       TINYINT NOT NULL DEFAULT 1,  -- ordem da aula dentro da semana (por tipo)
    titulo      VARCHAR(160) NOT NULL,
    estrutura   VARCHAR(160) NULL,          -- estrutura-base da aula (ex.: I have to…)
    tarefa      VARCHAR(255) NULL,          -- tarefa entre encontros
    CONSTRAINT fk_aulamod_curso  FOREIGN KEY (curso_id)  REFERENCES cursos(id),
    CONSTRAINT fk_aulamod_modulo FOREIGN KEY (modulo_id) REFERENCES curso_modulos(id),
    CONSTRAINT uq_aulamod UNIQUE (curso_id, semana, tipo, ordem)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ALUNOS: cadastro dos alunos da mentora. Os alunos não fazem login no sistema.
CREATE TABLE alunos (
    id               INT AUTO_INCREMENT PRIMARY KEY,
    nome             VARCHAR(120) NOT NULL,
    email            VARCHAR(160) NULL,
    telefone         VARCHAR(30)  NULL,
    nicho            VARCHAR(80)  NULL,          -- ex.: 'Advocacia', 'Tecnologia (TI)'
    data_inicio      DATE         NOT NULL DEFAULT (CURRENT_DATE),
    contrato_link    VARCHAR(500) NULL,
    ativo            TINYINT(1)   NOT NULL DEFAULT 1,
    data_inativacao  DATE         NULL,
    motivo_inativacao VARCHAR(255) NULL,
    curso_id         INT NULL,                   -- curso contratado
    data_fim_prevista DATE        NULL,
    nivel_inicial    ENUM('pessoal','social','profissional','leadership','expand') NULL,
    nivel_alvo       ENUM('pessoal','social','profissional','leadership','expand') NULL,
    cena_objetivo    VARCHAR(255) NULL,          -- Mapa da Cena: o compromisso real do aluno
    data_cena        DATE         NULL,          -- data prevista desse compromisso
    criado_em        DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_aluno_curso FOREIGN KEY (curso_id) REFERENCES cursos(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- LEADS: possíveis alunos e funil de acompanhamento (RF05).
CREATE TABLE leads (
    id          INT AUTO_INCREMENT PRIMARY KEY,
    nome        VARCHAR(120) NOT NULL,
    email       VARCHAR(160) NULL,
    telefone    VARCHAR(30)  NULL,
    origem      VARCHAR(60)  NULL,               -- ex.: 'Instagram', 'Indicação', 'LinkedIn'
    nicho       VARCHAR(80)  NULL,
    status      ENUM('novo','em_contato','convertido','desistiu') NOT NULL DEFAULT 'novo',
    observacao  VARCHAR(500) NULL,
    aluno_id    INT NULL,                        -- preenchido quando o lead vira aluno
    criado_em   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_lead_aluno FOREIGN KEY (aluno_id) REFERENCES alunos(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- MATERIAIS: e-books, PDFs e outros. De um aluno, de um curso ou geral
-- (aluno_id e curso_id NULL). O link é https:// ou um arquivo da pasta public/materiais.
CREATE TABLE materiais (
    id          INT AUTO_INCREMENT PRIMARY KEY,
    aluno_id    INT NULL,
    curso_id    INT NULL,
    titulo      VARCHAR(160) NOT NULL,
    tipo        VARCHAR(30)  NOT NULL DEFAULT 'PDF',
    link        VARCHAR(500) NOT NULL,
    criado_em   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_material_aluno FOREIGN KEY (aluno_id) REFERENCES alunos(id),
    CONSTRAINT fk_material_curso FOREIGN KEY (curso_id) REFERENCES cursos(id),
    CONSTRAINT ck_material_dono  CHECK (aluno_id IS NULL OR curso_id IS NULL)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- AULAS_GRAVADAS: links das gravações. De um aluno, de um curso ou geral.
CREATE TABLE aulas_gravadas (
    id          INT AUTO_INCREMENT PRIMARY KEY,
    aluno_id    INT NULL,
    curso_id    INT NULL,
    titulo      VARCHAR(160) NOT NULL,
    link        VARCHAR(500) NOT NULL,
    data_aula   DATE         NOT NULL DEFAULT (CURRENT_DATE),
    CONSTRAINT fk_gravacao_aluno FOREIGN KEY (aluno_id) REFERENCES alunos(id),
    CONSTRAINT fk_gravacao_curso FOREIGN KEY (curso_id) REFERENCES cursos(id),
    CONSTRAINT ck_gravacao_dono  CHECK (aluno_id IS NULL OR curso_id IS NULL)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ETAPAS_CURSO: currículo montado individualmente para cada aluno.
CREATE TABLE etapas_curso (
    id              INT AUTO_INCREMENT PRIMARY KEY,
    aluno_id        INT NOT NULL,
    titulo          VARCHAR(160) NOT NULL,
    ordem           INT NOT NULL DEFAULT 0,
    semana          TINYINT NULL,               -- semana do curso
    tipo            ENUM('ao_vivo','gravada') NULL, -- aula ao vivo ou gravada (vem do curso)
    modulo          VARCHAR(160) NULL,          -- fase do curso de onde a etapa veio
    data_prevista   DATE NULL,                  -- início previsto da semana
    status          ENUM('pendente','concluida') NOT NULL DEFAULT 'pendente',
    data_conclusao  DATE NULL,
    CONSTRAINT fk_etapa_aluno FOREIGN KEY (aluno_id) REFERENCES alunos(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- AGENDAMENTOS: aulas e entrevistas. Uma entrevista pode ser com um lead
-- (backlog US02: "o agendamento fica vinculado a um aluno ou lead").
CREATE TABLE agendamentos (
    id                     INT AUTO_INCREMENT PRIMARY KEY,
    tipo                   ENUM('aula','entrevista','reposicao') NOT NULL DEFAULT 'aula',
    aluno_id               INT NULL,
    lead_id                INT NULL,
    data_aula              DATE NOT NULL,
    hora_inicio            TIME NOT NULL,
    hora_fim               TIME NOT NULL,
    horario_nobre          TINYINT(1) NOT NULL DEFAULT 0,
    status                 ENUM('agendada','realizada','cancelada') NOT NULL DEFAULT 'agendada',
    motivo_cancelamento    VARCHAR(255) NULL,
    cancelado_em           DATETIME NULL,
    agendamento_origem_id  INT NULL,             -- se for reposição: a aula que foi perdida
    observacao             VARCHAR(500) NULL,
    criado_em              DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_ag_aluno  FOREIGN KEY (aluno_id) REFERENCES alunos(id),
    CONSTRAINT fk_ag_lead   FOREIGN KEY (lead_id)  REFERENCES leads(id),
    CONSTRAINT fk_ag_origem FOREIGN KEY (agendamento_origem_id) REFERENCES agendamentos(id),
    CONSTRAINT ck_ag_pessoa CHECK (aluno_id IS NOT NULL OR lead_id IS NOT NULL),
    CONSTRAINT ck_ag_horas  CHECK (hora_fim > hora_inicio),
    INDEX idx_ag_data (data_aula, hora_inicio)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- FREQUENCIA: presença ou falta de cada aula realizada.
CREATE TABLE frequencia (
    id                        INT AUTO_INCREMENT PRIMARY KEY,
    agendamento_id            INT NOT NULL UNIQUE,
    aluno_id                  INT NOT NULL,
    presente                  TINYINT(1) NOT NULL DEFAULT 1,
    reposta                   TINYINT(1) NOT NULL DEFAULT 0,
    reposicao_agendamento_id  INT NULL,
    registrado_em             DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_freq_ag     FOREIGN KEY (agendamento_id) REFERENCES agendamentos(id),
    CONSTRAINT fk_freq_aluno  FOREIGN KEY (aluno_id) REFERENCES alunos(id),
    CONSTRAINT fk_freq_repos  FOREIGN KEY (reposicao_agendamento_id) REFERENCES agendamentos(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ATIVIDADES: tarefas propostas ao aluno.
CREATE TABLE atividades (
    id            INT AUTO_INCREMENT PRIMARY KEY,
    aluno_id      INT NOT NULL,
    titulo        VARCHAR(160) NOT NULL,
    descricao     VARCHAR(500) NULL,
    data_entrega  DATE NULL,
    status        ENUM('pendente','entregue','atrasada') NOT NULL DEFAULT 'pendente',
    CONSTRAINT fk_ativ_aluno FOREIGN KEY (aluno_id) REFERENCES alunos(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- FINANCEIRO: parcelas e pagamentos de cada aluno.
CREATE TABLE financeiro (
    id              INT AUTO_INCREMENT PRIMARY KEY,
    aluno_id        INT NOT NULL,
    descricao       VARCHAR(120) NOT NULL DEFAULT 'Mensalidade',
    valor           DECIMAL(10,2) NOT NULL,
    vencimento      DATE NOT NULL,
    status          ENUM('pendente','pago','atrasado') NOT NULL DEFAULT 'pendente',
    data_pagamento  DATE NULL,
    forma_pagamento VARCHAR(30) NULL,            -- ex.: 'Pix', 'Transferência'
    CONSTRAINT fk_fin_aluno FOREIGN KEY (aluno_id) REFERENCES alunos(id),
    CONSTRAINT ck_fin_valor CHECK (valor >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- DIARIO_BORDO: anotações da mentora sobre cada aluno (RF17).
CREATE TABLE diario_bordo (
    id             INT AUTO_INCREMENT PRIMARY KEY,
    aluno_id       INT NOT NULL,
    data_registro  DATE NOT NULL DEFAULT (CURRENT_DATE),
    anotacao       TEXT NOT NULL,
    CONSTRAINT fk_diario_aluno FOREIGN KEY (aluno_id) REFERENCES alunos(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Observação: não usamos ON DELETE CASCADE nos dados do aluno. O aluno
-- é INATIVADO (sp_inativar_aluno), nunca apagado, para preservar o histórico.


-- =====================================================================
-- 2. VIEWS
-- =====================================================================

-- Próximas aulas e entrevistas (Dashboard e Agenda).
CREATE VIEW vw_proximas_aulas AS
SELECT  ag.id              AS agendamento_id,
        ag.tipo,
        COALESCE(a.nome, l.nome) AS pessoa,
        CASE WHEN ag.aluno_id IS NOT NULL THEN 'aluno' ELSE 'lead' END AS vinculo,
        ag.data_aula,
        ag.hora_inicio,
        ag.hora_fim,
        ag.horario_nobre,
        ag.observacao
FROM agendamentos ag
LEFT JOIN alunos a ON a.id = ag.aluno_id
LEFT JOIN leads  l ON l.id = ag.lead_id
WHERE ag.status = 'agendada'
  AND ag.data_aula >= CURRENT_DATE
ORDER BY ag.data_aula, ag.hora_inicio;

-- Frequência por aluno (Detalhe do aluno).
CREATE VIEW vw_frequencia_aluno AS
SELECT  a.id   AS aluno_id,
        a.nome AS aluno,
        COUNT(f.id)                                   AS aulas_registradas,
        COALESCE(SUM(f.presente = 1), 0)              AS presencas,
        COALESCE(SUM(f.presente = 0), 0)              AS faltas,
        COALESCE(SUM(f.presente = 0 AND f.reposta = 1), 0) AS faltas_repostas,
        ROUND(100 * COALESCE(SUM(f.presente = 1), 0) / NULLIF(COUNT(f.id), 0), 1) AS percentual_frequencia
FROM alunos a
LEFT JOIN frequencia f ON f.aluno_id = a.id
WHERE a.ativo = 1
GROUP BY a.id, a.nome;

-- Progresso do curso por aluno (Detalhe do aluno e Dashboard).
CREATE VIEW vw_progresso_aluno AS
SELECT  a.id   AS aluno_id,
        a.nome AS aluno,
        COUNT(e.id)                          AS total_etapas,
        COALESCE(SUM(e.status = 'concluida'), 0) AS etapas_concluidas,
        ROUND(100 * COALESCE(SUM(e.status = 'concluida'), 0) / NULLIF(COUNT(e.id), 0), 1) AS percentual_progresso
FROM alunos a
LEFT JOIN etapas_curso e ON e.aluno_id = a.id
WHERE a.ativo = 1
GROUP BY a.id, a.nome;

-- Parcelas pendentes e atrasadas (Financeiro e Dashboard).
CREATE VIEW vw_financeiro_pendencias AS
SELECT  fi.id   AS financeiro_id,
        a.id    AS aluno_id,
        a.nome  AS aluno,
        fi.descricao,
        fi.valor,
        fi.vencimento,
        fi.status,
        GREATEST(DATEDIFF(CURRENT_DATE, fi.vencimento), 0) AS dias_atraso
FROM financeiro fi
JOIN alunos a ON a.id = fi.aluno_id
WHERE fi.status IN ('pendente','atrasado')
ORDER BY fi.vencimento;

-- Atividades pendentes ou atrasadas (Detalhe do aluno).
CREATE VIEW vw_atividades_pendentes AS
SELECT  at.id   AS atividade_id,
        a.id    AS aluno_id,
        a.nome  AS aluno,
        at.titulo,
        at.data_entrega,
        at.status
FROM atividades at
JOIN alunos a ON a.id = at.aluno_id
WHERE at.status IN ('pendente','atrasada')
  AND a.ativo = 1
ORDER BY at.data_entrega;

-- Funil de leads (tela Leads).
CREATE VIEW vw_funil_leads AS
SELECT  s.status,
        COUNT(l.id) AS quantidade
FROM (SELECT 'novo' AS status, 1 AS ordem UNION ALL
      SELECT 'em_contato', 2 UNION ALL
      SELECT 'convertido', 3 UNION ALL
      SELECT 'desistiu',   4) s
LEFT JOIN leads l ON l.status = s.status
GROUP BY s.status, s.ordem
ORDER BY s.ordem;

-- Resumo da operação (Dashboard). Uma linha só.
CREATE VIEW vw_resumo_dashboard AS
SELECT
    (SELECT COUNT(*) FROM alunos WHERE ativo = 1) AS alunos_ativos,
    (SELECT COUNT(*) FROM agendamentos
      WHERE status = 'agendada'
        AND YEARWEEK(data_aula, 1) = YEARWEEK(CURRENT_DATE, 1)) AS aulas_semana,
    (SELECT COALESCE(SUM(valor), 0) FROM financeiro WHERE status IN ('pendente','atrasado')) AS valor_a_receber,
    (SELECT COUNT(*) FROM financeiro WHERE status = 'atrasado') AS parcelas_atrasadas,
    (SELECT COUNT(*) FROM atividades WHERE status = 'atrasada') AS atividades_atrasadas,
    (SELECT COUNT(*) FROM leads WHERE status IN ('novo','em_contato')) AS leads_em_aberto;


-- Cronograma de cada aluno: semanas do curso, datas e situação (RF19, RF21).
CREATE VIEW vw_cronograma_aluno AS
SELECT  a.id    AS aluno_id,
        a.nome  AS aluno,
        c.nome  AS curso,
        e.semana,
        e.tipo,
        e.modulo,
        e.titulo,
        e.data_prevista                        AS inicio_semana,
        e.data_prevista + INTERVAL 6 DAY       AS fim_semana,
        e.status,
        CASE
          WHEN e.status = 'concluida' THEN 'concluída'
          WHEN CURRENT_DATE BETWEEN e.data_prevista AND e.data_prevista + INTERVAL 6 DAY THEN 'semana atual'
          WHEN e.data_prevista < CURRENT_DATE THEN 'atrasada'
          ELSE 'prevista'
        END AS situacao,
        (SELECT COUNT(*) FROM agendamentos ag
          WHERE ag.aluno_id = a.id AND ag.status <> 'cancelada'
            AND ag.data_aula BETWEEN e.data_prevista AND e.data_prevista + INTERVAL 6 DAY) AS aulas_ao_vivo_na_semana
FROM etapas_curso e
JOIN alunos a      ON a.id = e.aluno_id
LEFT JOIN cursos c ON c.id = a.curso_id
WHERE a.ativo = 1
ORDER BY a.nome, e.semana, e.ordem;

-- Cursos com quantidade de alunos ativos (tela Cursos).
CREATE VIEW vw_cursos_resumo AS
SELECT  c.id   AS curso_id,
        c.nome,
        c.modalidade,
        c.aulas_online_semana,
        c.aulas_gravadas_semana,
        c.duracao_semanas,
        c.valor,
        c.modelo,
        (SELECT COUNT(*) FROM curso_modulos m WHERE m.curso_id = c.id) AS modulos,
        (SELECT COUNT(*) FROM curso_aulas_modelo am WHERE am.curso_id = c.id) AS aulas,
        (SELECT COUNT(*) FROM alunos a WHERE a.curso_id = c.id AND a.ativo = 1) AS alunos_ativos
FROM cursos c
WHERE c.ativo = 1
ORDER BY c.id;

-- =====================================================================
-- 3. FUNÇÃO AUXILIAR E STORED PROCEDURES
-- =====================================================================
DELIMITER $$

-- Regra do horário nobre (igual à função is_horario_nobre do protótipo):
-- qualquer horário aos sábados OU antes das 08:00 ou a partir das 20:00.
CREATE FUNCTION fn_horario_nobre(p_data DATE, p_hora TIME)
RETURNS TINYINT
DETERMINISTIC
BEGIN
    IF DAYOFWEEK(p_data) = 7 THEN          -- 1 = domingo ... 7 = sábado
        RETURN 1;
    END IF;
    IF p_hora < '08:00:00' OR p_hora >= '20:00:00' THEN
        RETURN 1;
    END IF;
    RETURN 0;
END$$

-- Agenda uma aula/entrevista: confere conflito de horário, calcula o
-- horário nobre e devolve o id criado.
CREATE PROCEDURE sp_agendar_aula(
    IN  p_aluno_id    INT,
    IN  p_lead_id     INT,
    IN  p_tipo        VARCHAR(20),
    IN  p_data        DATE,
    IN  p_hora_inicio TIME,
    IN  p_hora_fim    TIME,
    IN  p_observacao  VARCHAR(500),
    OUT p_agendamento_id INT
)
BEGIN
    IF p_aluno_id IS NULL AND p_lead_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Informe um aluno ou um lead.';
    END IF;
    IF p_hora_fim <= p_hora_inicio THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A hora final deve ser maior que a inicial.';
    END IF;
    IF p_aluno_id IS NOT NULL AND
       (SELECT ativo FROM alunos WHERE id = p_aluno_id) IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Aluno não encontrado.';
    END IF;
    IF p_aluno_id IS NOT NULL AND
       (SELECT ativo FROM alunos WHERE id = p_aluno_id) = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Aluno inativo: não é possível agendar.';
    END IF;
    -- Conflito: outro compromisso ativo que se sobrepõe ao intervalo
    IF EXISTS (SELECT 1 FROM agendamentos
               WHERE data_aula = p_data
                 AND status = 'agendada'
                 AND p_hora_inicio < hora_fim
                 AND p_hora_fim   > hora_inicio) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Conflito de horário com outro agendamento.';
    END IF;

    INSERT INTO agendamentos (tipo, aluno_id, lead_id, data_aula, hora_inicio, hora_fim,
                              horario_nobre, observacao)
    VALUES (COALESCE(p_tipo, 'aula'), p_aluno_id, p_lead_id, p_data, p_hora_inicio, p_hora_fim,
            fn_horario_nobre(p_data, p_hora_inicio), p_observacao);

    SET p_agendamento_id = LAST_INSERT_ID();
END$$

-- Cancela com motivo e data (cancelamento rastreável - RF08).
CREATE PROCEDURE sp_cancelar_aula(
    IN p_agendamento_id INT,
    IN p_motivo         VARCHAR(255)
)
BEGIN
    DECLARE v_status VARCHAR(20);
    SELECT status INTO v_status FROM agendamentos WHERE id = p_agendamento_id;

    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Agendamento não encontrado.';
    END IF;
    IF v_status <> 'agendada' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Só é possível cancelar um agendamento com status agendada.';
    END IF;
    IF p_motivo IS NULL OR TRIM(p_motivo) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Informe o motivo do cancelamento.';
    END IF;

    UPDATE agendamentos
       SET status = 'cancelada',
           motivo_cancelamento = p_motivo,
           cancelado_em = NOW()
     WHERE id = p_agendamento_id;

    INSERT INTO logs_acesso (acao, detalhe)
    VALUES ('cancelou_aula', CONCAT('Agendamento ', p_agendamento_id, ': ', p_motivo));
END$$

-- Registra presença (1) ou falta (0) e marca a aula como realizada.
CREATE PROCEDURE sp_registrar_frequencia(
    IN p_agendamento_id INT,
    IN p_presente       TINYINT
)
BEGIN
    DECLARE v_aluno  INT;
    DECLARE v_status VARCHAR(20);

    SELECT aluno_id, status INTO v_aluno, v_status
      FROM agendamentos WHERE id = p_agendamento_id;

    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Agendamento não encontrado.';
    END IF;
    IF v_aluno IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Frequência só se aplica a agendamentos de aluno.';
    END IF;
    IF v_status = 'cancelada' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Aula cancelada não recebe frequência.';
    END IF;

    -- Se já existir registro, atualiza; senão, cria.
    INSERT INTO frequencia (agendamento_id, aluno_id, presente)
    VALUES (p_agendamento_id, v_aluno, p_presente)
    ON DUPLICATE KEY UPDATE presente = VALUES(presente), registrado_em = NOW();

    UPDATE agendamentos SET status = 'realizada' WHERE id = p_agendamento_id;

    -- Se esta aula é uma reposição e o aluno compareceu, a falta original fica reposta.
    IF p_presente = 1 THEN
        UPDATE frequencia f
          JOIN agendamentos ag ON ag.id = p_agendamento_id
           SET f.reposta = 1
         WHERE f.agendamento_id = ag.agendamento_origem_id;
    END IF;
END$$

-- Agenda a reposição de uma falta e liga a nova aula à falta original.
CREATE PROCEDURE sp_registrar_reposicao(
    IN  p_frequencia_id INT,
    IN  p_data          DATE,
    IN  p_hora_inicio   TIME,
    IN  p_hora_fim      TIME,
    OUT p_agendamento_id INT
)
BEGIN
    DECLARE v_aluno    INT;
    DECLARE v_presente TINYINT;
    DECLARE v_origem   INT;
    DECLARE v_repos    INT;

    SELECT aluno_id, presente, agendamento_id, reposicao_agendamento_id
      INTO v_aluno, v_presente, v_origem, v_repos
      FROM frequencia WHERE id = p_frequencia_id;

    IF v_aluno IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Registro de frequência não encontrado.';
    END IF;
    IF v_presente = 1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Só faltas podem ter reposição.';
    END IF;
    IF v_repos IS NOT NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Esta falta já tem uma reposição agendada.';
    END IF;

    CALL sp_agendar_aula(v_aluno, NULL, 'reposicao', p_data, p_hora_inicio, p_hora_fim,
                         'Reposição de falta', p_agendamento_id);

    UPDATE agendamentos SET agendamento_origem_id = v_origem WHERE id = p_agendamento_id;
    UPDATE frequencia   SET reposicao_agendamento_id = p_agendamento_id WHERE id = p_frequencia_id;
END$$

-- Conclui uma etapa do curso.
CREATE PROCEDURE sp_concluir_etapa(IN p_etapa_id INT)
BEGIN
    IF NOT EXISTS (SELECT 1 FROM etapas_curso WHERE id = p_etapa_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Etapa não encontrada.';
    END IF;
    UPDATE etapas_curso
       SET status = 'concluida', data_conclusao = CURRENT_DATE
     WHERE id = p_etapa_id;
END$$

-- Dá baixa em uma parcela (RF16).
CREATE PROCEDURE sp_registrar_pagamento(
    IN p_financeiro_id   INT,
    IN p_data_pagamento  DATE,
    IN p_forma_pagamento VARCHAR(30)
)
BEGIN
    DECLARE v_status VARCHAR(20);
    SELECT status INTO v_status FROM financeiro WHERE id = p_financeiro_id;

    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Parcela não encontrada.';
    END IF;
    IF v_status = 'pago' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Esta parcela já está paga.';
    END IF;

    UPDATE financeiro
       SET status = 'pago',
           data_pagamento = COALESCE(p_data_pagamento, CURRENT_DATE),
           forma_pagamento = p_forma_pagamento
     WHERE id = p_financeiro_id;
END$$

-- Marca parcelas vencidas e atividades com prazo vencido como atrasadas.
-- O sistema chama esta procedure ao abrir o Dashboard.
CREATE PROCEDURE sp_atualizar_atrasos()
BEGIN
    UPDATE financeiro
       SET status = 'atrasado'
     WHERE status = 'pendente' AND vencimento < CURRENT_DATE;

    UPDATE atividades
       SET status = 'atrasada'
     WHERE status = 'pendente' AND data_entrega IS NOT NULL AND data_entrega < CURRENT_DATE;
END$$

-- Converte um lead em aluno (cria o aluno e marca o lead como convertido).
CREATE PROCEDURE sp_converter_lead(
    IN  p_lead_id  INT,
    OUT p_aluno_id INT
)
BEGIN
    DECLARE v_status VARCHAR(20);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SELECT status INTO v_status FROM leads WHERE id = p_lead_id;
    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lead não encontrado.';
    END IF;
    IF v_status = 'convertido' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Este lead já foi convertido.';
    END IF;

    START TRANSACTION;
        INSERT INTO alunos (nome, email, telefone, nicho)
        SELECT nome, email, telefone, nicho FROM leads WHERE id = p_lead_id;
        SET p_aluno_id = LAST_INSERT_ID();

        UPDATE leads SET status = 'convertido', aluno_id = p_aluno_id WHERE id = p_lead_id;
    COMMIT;
END$$

-- Inativa o aluno sem apagar o histórico e cancela as aulas futuras.
CREATE PROCEDURE sp_inativar_aluno(
    IN p_aluno_id INT,
    IN p_motivo   VARCHAR(255)
)
BEGIN
    IF NOT EXISTS (SELECT 1 FROM alunos WHERE id = p_aluno_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Aluno não encontrado.';
    END IF;

    UPDATE alunos
       SET ativo = 0, data_inativacao = CURRENT_DATE, motivo_inativacao = p_motivo
     WHERE id = p_aluno_id;

    UPDATE agendamentos
       SET status = 'cancelada',
           motivo_cancelamento = 'Aluno inativado',
           cancelado_em = NOW()
     WHERE aluno_id = p_aluno_id
       AND status = 'agendada'
       AND data_aula >= CURRENT_DATE;
END$$

-- Aplica um curso ao aluno: copia as aulas-modelo para as etapas do aluno,
-- com a data prevista de cada semana (RF19). Depois de aplicadas, as etapas
-- são do aluno e podem ser personalizadas; mudar o modelo não as altera (RN11).
CREATE PROCEDURE sp_aplicar_curso(
    IN p_aluno_id    INT,
    IN p_curso_id    INT,
    IN p_data_inicio DATE
)
BEGIN
    DECLARE v_semanas TINYINT;
    IF NOT EXISTS (SELECT 1 FROM alunos WHERE id = p_aluno_id AND ativo = 1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Aluno não encontrado ou inativo.';
    END IF;
    SELECT duracao_semanas INTO v_semanas FROM cursos WHERE id = p_curso_id AND ativo = 1;
    IF v_semanas IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Curso não encontrado ou inativo.';
    END IF;
    IF EXISTS (SELECT 1 FROM etapas_curso WHERE aluno_id = p_aluno_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Este aluno já tem um curso montado.';
    END IF;

    UPDATE alunos
       SET curso_id = p_curso_id,
           data_inicio = p_data_inicio,
           data_fim_prevista = p_data_inicio + INTERVAL (v_semanas * 7 - 1) DAY
     WHERE id = p_aluno_id;

    -- ordem = semana, depois gravadas (que preparam) e ao vivo, depois a ordem na semana
    INSERT INTO etapas_curso (aluno_id, titulo, ordem, semana, tipo, modulo, data_prevista)
    SELECT p_aluno_id, am.titulo,
           am.semana * 100 + IF(am.tipo = 'gravada', 0, 50) + am.ordem,
           am.semana, am.tipo, m.titulo,
           p_data_inicio + INTERVAL ((am.semana - 1) * 7) DAY
      FROM curso_aulas_modelo am
      JOIN curso_modulos m ON m.id = am.modulo_id
     WHERE am.curso_id = p_curso_id
     ORDER BY am.semana, am.tipo = 'ao_vivo', am.ordem;
END$$

-- Usa um curso existente (por exemplo, um dos pré-configurados) como base:
-- copia o curso, os módulos, as aulas e os materiais do curso para um curso
-- novo, que pode ser editado sem mudar o original. Devolve o id do curso novo.
CREATE PROCEDURE sp_duplicar_curso(
    IN  p_curso_origem INT,
    IN  p_novo_nome    VARCHAR(120),
    OUT p_novo_id      INT
)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF NOT EXISTS (SELECT 1 FROM cursos WHERE id = p_curso_origem) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Curso de origem não encontrado.';
    END IF;
    IF p_novo_nome IS NULL OR TRIM(p_novo_nome) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Informe o nome do novo curso.';
    END IF;
    IF EXISTS (SELECT 1 FROM cursos WHERE nome = TRIM(p_novo_nome)) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Já existe um curso com esse nome.';
    END IF;

    START TRANSACTION;
        INSERT INTO cursos (nome, modalidade, aulas_online_semana, aulas_gravadas_semana,
                            duracao_semanas, descricao, valor, modelo, ativo)
        SELECT TRIM(p_novo_nome), modalidade, aulas_online_semana, aulas_gravadas_semana,
               duracao_semanas, descricao, valor, 0, 1
          FROM cursos WHERE id = p_curso_origem;
        SET p_novo_id = LAST_INSERT_ID();

        INSERT INTO curso_modulos (curso_id, ordem, titulo, pilar, semana_inicio, semana_fim, objetivo)
        SELECT p_novo_id, ordem, titulo, pilar, semana_inicio, semana_fim, objetivo
          FROM curso_modulos WHERE curso_id = p_curso_origem;

        -- cada aula vai para o módulo de mesma ordem no curso novo
        INSERT INTO curso_aulas_modelo (curso_id, modulo_id, semana, tipo, ordem, titulo, estrutura, tarefa)
        SELECT p_novo_id, mn.id, am.semana, am.tipo, am.ordem, am.titulo, am.estrutura, am.tarefa
          FROM curso_aulas_modelo am
          JOIN curso_modulos mo ON mo.id = am.modulo_id
          JOIN curso_modulos mn ON mn.curso_id = p_novo_id AND mn.ordem = mo.ordem
         WHERE am.curso_id = p_curso_origem;

        INSERT INTO materiais (curso_id, titulo, tipo, link)
        SELECT p_novo_id, titulo, tipo, link FROM materiais WHERE curso_id = p_curso_origem;

        INSERT INTO aulas_gravadas (curso_id, titulo, link, data_aula)
        SELECT p_novo_id, titulo, link, data_aula FROM aulas_gravadas WHERE curso_id = p_curso_origem;
    COMMIT;
END$$

DELIMITER ;

-- Dados do backup (preservados integralmente)
START TRANSACTION;

INSERT INTO `usuarios` (`id`, `nome`, `email`, `senha_hash`, `perfil`, `ativo`, `criado_em`) VALUES
(1, 'Mentora', 'mentora@luvia.local', '$2y$12$4MxfdXJC8sx7ajt4jNEpoeGfg8QjVI7BEMRB71LDJeHJZ5mYyZSTS', 'mentora_admin', 1, '2026-11-30 09:22:51');

INSERT INTO `logs_acesso` (`id`, `usuario_id`, `acao`, `detalhe`, `criado_em`) VALUES
(1, 1, 'login', NULL, '2026-11-30 09:23:49'),
(2, 1, 'aluno_cadastrado', 'Carlos', '2026-11-30 09:27:14'),
(3, 1, 'aluno_cadastrado', 'Luiza', '2026-11-30 09:30:13'),
(4, 1, 'aluno_cadastrado', 'Roberto', '2026-11-30 09:32:56'),
(5, 1, 'pagamento_registrado', 'Parcela 1/3 · R$ 568,90', '2026-11-30 09:42:58'),
(6, 1, 'pagamento_registrado', 'Parcela 1/3 · R$ 568,90', '2026-11-30 09:43:07');

INSERT INTO `cursos` (`id`, `nome`, `modalidade`, `aulas_online_semana`, `aulas_gravadas_semana`, `duracao_semanas`, `descricao`, `valor`, `modelo`, `ativo`) VALUES
(1, 'Inglês Indutivo · Programa Híbrido', 'hibrida', 1, 1, 12, 'Método Indutivo: 1 encontro ao vivo e 1 videoaula por semana. Trilha das 37 aulas do e-book Inglês Indutivo, em 10 fases, do I\'m… ao Working. A videoaula apresenta os mapas da semana; o encontro ao vivo ensaia as estruturas na cena do aluno.', NULL, 1, 1),
(2, 'Inglês Indutivo · Programa VIP', 'individual', 3, 2, 12, 'Método Indutivo em ritmo intensivo: 3 encontros ao vivo só com o aluno e 2 videoaulas por semana. Mesma trilha das 37 aulas do e-book Inglês Indutivo, construída sobre a cena real do aluno.', NULL, 1, 1),
(3, 'Entrevista de Liderança Bilíngue', 'sprint', 3, 0, 4, 'Treinamento de 12 aulas para entrevistas de liderança em português e inglês. Vocabulário não aprova ninguém: o aluno aprende a entender a intenção de cada pergunta, organizar a ideia e responder com autoridade, pelos pilares Cenário, Essência, Nicho, Atuação e Estreia.', NULL, 1, 1),
(4, 'Comunicação Inteligente', 'corporativo', 1, 0, 4, 'Comunicação para a vida e para os negócios: por que a comunicação falha, os estilos de comunicação, os quatro pilares (inteligência emocional, escuta ativa, assertividade e comunicação não violenta) e a Fórmula da Clareza.', NULL, 1, 1),
(5, 'Comunicação Magnética', 'individual', 2, 0, 12, 'Curso personalizado de presença em vídeo, montado para uma aluna específica (caso fictício: dona de uma loja de malhas). Desperte sua autoridade interior e domine a tela, em 4 módulos e 24 aulas.', NULL, 1, 1);

INSERT INTO `curso_modulos` (`id`, `curso_id`, `ordem`, `titulo`, `pilar`, `semana_inicio`, `semana_fim`, `objetivo`) VALUES
(1, 1, 1, 'Fase 1 · Quem eu sou e o que eu faço', 'Fase 1', 1, 3, 'Aulas 1 a 7 do e-book'),
(2, 1, 2, 'Fase 2 · Com quem, onde, para onde e por quê', 'Fase 2', 4, 4, 'Aulas 8 a 11 do e-book'),
(3, 1, 3, 'Fases 3 e 4 · Quando, números e dados pessoais', 'Fases 3 e 4', 5, 5, 'Aulas 12 a 16 do e-book'),
(4, 1, 4, 'Fase 5 · Perguntas', 'Fase 5', 6, 7, 'Aulas 17 a 21 do e-book'),
(5, 1, 5, 'Fase 6 · As pessoas da minha vida', 'Fase 6', 8, 8, 'Aulas 22 a 24 do e-book'),
(6, 1, 6, 'Fases 7 e 8 · O futuro e ideias com duas ações', 'Fases 7 e 8', 9, 10, 'Aulas 25 a 30 do e-book'),
(7, 1, 7, 'Fases 8 e 9 · Duas ações e ações em modos diferentes', 'Fases 8 e 9', 11, 11, 'Aulas 31 a 34 do e-book'),
(8, 1, 8, 'Fase 10 · Negar e transformar', 'Fase 10', 12, 12, 'Aulas 35 a 37 do e-book'),
(9, 2, 1, 'Fase 1 · Quem eu sou e o que eu faço', 'Fase 1', 1, 3, 'Aulas 1 a 7 do e-book'),
(10, 2, 2, 'Fase 2 · Com quem, onde, para onde e por quê', 'Fase 2', 4, 4, 'Aulas 8 a 11 do e-book'),
(11, 2, 3, 'Fases 3 e 4 · Quando, números e dados pessoais', 'Fases 3 e 4', 5, 5, 'Aulas 12 a 16 do e-book'),
(12, 2, 4, 'Fase 5 · Perguntas', 'Fase 5', 6, 7, 'Aulas 17 a 21 do e-book'),
(13, 2, 5, 'Fase 6 · As pessoas da minha vida', 'Fase 6', 8, 8, 'Aulas 22 a 24 do e-book'),
(14, 2, 6, 'Fases 7 e 8 · O futuro e ideias com duas ações', 'Fases 7 e 8', 9, 10, 'Aulas 25 a 30 do e-book'),
(15, 2, 7, 'Fases 8 e 9 · Duas ações e ações em modos diferentes', 'Fases 8 e 9', 11, 11, 'Aulas 31 a 34 do e-book'),
(16, 2, 8, 'Fase 10 · Negar e transformar', 'Fase 10', 12, 12, 'Aulas 35 a 37 do e-book'),
(17, 3, 1, 'Cenário', 'Cenário', 1, 1, 'Aulas 01 e 02'),
(18, 3, 2, 'Essência', 'Essência', 1, 2, 'Aulas 03 e 04'),
(19, 3, 3, 'Nicho', 'Nicho', 2, 2, 'Aulas 05 e 06'),
(20, 3, 4, 'Atuação', 'Atuação', 3, 4, 'Aulas 07 a 11'),
(21, 3, 5, 'Estreia', 'Estreia', 4, 4, 'Aula 12'),
(22, 4, 1, 'Por que a comunicação falha', 'Ruídos', 1, 1, 'Filtragem e distorção, falta de escuta e feedback, falta de clareza'),
(23, 4, 2, 'Estilos de comunicação', 'Autoconsciência', 2, 2, 'Passivo, agressivo, passivo-agressivo e assertivo'),
(24, 4, 3, 'Os quatro pilares da Comunicação Inteligente', 'Comunicação Inteligente', 3, 3, 'Inteligência emocional, escuta ativa, assertividade e comunicação não violenta'),
(25, 4, 4, 'Fórmula da Clareza', 'Clareza', 4, 4, 'Ação principal, resultado ou motivo e impacto final'),
(26, 5, 1, 'A mudança de dentro para fora', 'Módulo 1', 1, 4, 'Desatando as travas da timidez'),
(27, 5, 2, 'A arte da fala intencional', 'Módulo 2', 5, 6, 'Copywriting e gatilhos mentais'),
(28, 5, 3, 'Treino prático guiado no chão de loja', 'Módulo 3', 7, 9, 'Enquadramento, simulação e primeiros vídeos'),
(29, 5, 4, 'Ensaio de live, metrificação e autonomia', 'Módulo 4', 10, 12, 'Live, métricas e plano de autonomia');

INSERT INTO `curso_aulas_modelo` (`id`, `curso_id`, `modulo_id`, `semana`, `tipo`, `ordem`, `titulo`, `estrutura`, `tarefa`) VALUES
(1, 1, 1, 1, 'gravada', 1, 'Aula gravada 1 · Quem eu sou, o que eu faço e onde eu faço (mapas 1 a 13)', 'I\'m · I + ação · at, in, on · to', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(2, 1, 1, 1, 'ao_vivo', 1, 'Encontro ao vivo · I\'m… · He\'s · She\'s (aulas 1 a 2)', 'I\'m… | He\'s · She\'s', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(3, 1, 1, 2, 'gravada', 1, 'Videoaula dos mapas · My Day · My Job Routine (aulas 3 a 4)', 'I + ação (rotina) | At work, I…', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(4, 1, 1, 2, 'ao_vivo', 1, 'Encontro ao vivo · My Day · My Job Routine (aulas 3 a 4)', 'I + ação (rotina) | At work, I…', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(5, 1, 1, 3, 'gravada', 1, 'Videoaula dos mapas · My Weekend Routine · Body Actions · Move & Rest (aulas 5 a 7)', 'I + ação (fim de semana) | Ações do corpo | go · come · travel · stay · rest', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(6, 1, 1, 3, 'ao_vivo', 1, 'Encontro ao vivo · My Weekend Routine · Body Actions · Move & Rest (aulas 5 a 7)', 'I + ação (fim de semana) | Ações do corpo | go · come · travel · stay · rest', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(7, 1, 2, 4, 'gravada', 1, 'Videoaula dos mapas · With · In · To · Because (aulas 8 a 11)', 'with | in | to | because', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(8, 1, 2, 4, 'ao_vivo', 1, 'Encontro ao vivo · With · In · To · Because (aulas 8 a 11)', 'with | in | to | because', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(9, 1, 3, 5, 'gravada', 1, 'Videoaula dos mapas · Parts of the Day · At + Time · Teen × Ty · My… is… · Spell It (aulas 12 a 16)', 'in the morning · in the afternoon · at night | at + horário | números pelo uso real | My… is… | soletrar', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(10, 1, 3, 5, 'ao_vivo', 1, 'Encontro ao vivo · Parts of the Day · At + Time · Teen × Ty · My… is… · Spell It (aulas 12 a 16)', 'in the morning · in the afternoon · at night | at + horário | números pelo uso real | My… is… | soletrar', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(11, 1, 4, 6, 'gravada', 1, 'Videoaula dos mapas · Are you? × Do you? · Is he? × Does he? · Where and How (aulas 17 a 19)', 'Are you? × Do you? | Is he? × Does he? | to be no presente e no passado', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(12, 1, 4, 6, 'ao_vivo', 1, 'Encontro ao vivo · Are you? × Do you? · Is he? × Does he? · Where and How (aulas 17 a 19)', 'Are you? × Do you? | Is he? × Does he? | to be no presente e no passado', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(13, 1, 4, 7, 'gravada', 1, 'Videoaula dos mapas · Was / Were × Did · Open Questions (aulas 20 a 21)', 'Was / Were × Did | When? What? Where? Who? Why? How?', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(14, 1, 4, 7, 'ao_vivo', 1, 'Encontro ao vivo · Was / Were × Did · Open Questions (aulas 20 a 21)', 'Was / Were × Did | When? What? Where? Who? Why? How?', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(15, 1, 5, 8, 'gravada', 1, 'Videoaula dos mapas · This is my… · Is he your…? · My mother works (aulas 22 a 24)', 'This is my… | Is he your…? | terceira pessoa com -s', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(16, 1, 5, 8, 'ao_vivo', 1, 'Encontro ao vivo · This is my… · Is he your…? · My mother works (aulas 22 a 24)', 'This is my… | Is he your…? | terceira pessoa com -s', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(17, 1, 6, 9, 'gravada', 1, 'Videoaula dos mapas · Will · Will you…? · I like to (aulas 25 a 27)', 'will | Will you…? | I like to', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(18, 1, 6, 9, 'ao_vivo', 1, 'Encontro ao vivo · Will · Will you…? · I like to (aulas 25 a 27)', 'will | Will you…? | I like to', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(19, 1, 6, 10, 'gravada', 1, 'Videoaula dos mapas · I have to · I need to · Want · Prefer · Intend (aulas 28 a 30)', 'I have to | I need to … because… | I want to · I prefer to · I intend to', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(20, 1, 6, 10, 'ao_vivo', 1, 'Encontro ao vivo · I have to · I need to · Want · Prefer · Intend (aulas 28 a 30)', 'I have to | I need to … because… | I want to · I prefer to · I intend to', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(21, 1, 7, 11, 'gravada', 1, 'Videoaula dos mapas · Do you like to…? · Will need to… · Can · Should · Might… · I can go · Can I go? (aulas 31 a 34)', 'Do / Does / Did + 2 ações | will + 2 ações | modais | modal na frase e na pergunta', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(22, 1, 7, 11, 'ao_vivo', 1, 'Encontro ao vivo · Do you like to…? · Will need to… · Can · Should · Might… · I can go · Can I go? (aulas 31 a 34)', 'Do / Does / Did + 2 ações | will + 2 ações | modais | modal na frase e na pergunta', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(23, 1, 8, 12, 'gravada', 1, 'Videoaula dos mapas · Not · Worked · Went · Working (aulas 35 a 37)', 'don\'t · doesn\'t · didn\'t · won\'t | passado regular e irregular | to be + -ing', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(24, 1, 8, 12, 'ao_vivo', 1, 'Encontro ao vivo · Not · Worked · Went · Working (aulas 35 a 37)', 'don\'t · doesn\'t · didn\'t · won\'t | passado regular e irregular | to be + -ing', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(25, 2, 9, 1, 'gravada', 1, 'Aula gravada 1 · Parte 1: I\'m, quem eu sou e onde eu estou (mapas 1 a 6)', 'I\'m · at, in, on', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(26, 2, 9, 1, 'gravada', 2, 'Aula gravada 1 · Parte 2: o que eu faço, onde e para quem (mapas 7 a 13)', 'I + ação · at, in, on · to', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(27, 2, 9, 1, 'ao_vivo', 1, 'Encontro ao vivo · I\'m… (aula 1)', 'I\'m…', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(28, 2, 9, 1, 'ao_vivo', 2, 'Encontro ao vivo · He\'s · She\'s (aula 2)', 'He\'s · She\'s', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(29, 2, 9, 1, 'ao_vivo', 3, 'Encontro ao vivo · Frase inteira e cena inteira: I\'m… · He\'s · She\'s', 'I\'m… | He\'s · She\'s', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(30, 2, 9, 2, 'gravada', 1, 'Videoaula dos mapas · My Day (aula 3)', 'I + ação (rotina)', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(31, 2, 9, 2, 'gravada', 2, 'Videoaula dos mapas · My Job Routine (aula 4)', 'At work, I…', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(32, 2, 9, 2, 'ao_vivo', 1, 'Encontro ao vivo · My Day (aula 3)', 'I + ação (rotina)', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(33, 2, 9, 2, 'ao_vivo', 2, 'Encontro ao vivo · My Job Routine (aula 4)', 'At work, I…', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(34, 2, 9, 2, 'ao_vivo', 3, 'Encontro ao vivo · Frase inteira e cena inteira: My Day · My Job Routine', 'I + ação (rotina) | At work, I…', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(35, 2, 9, 3, 'gravada', 1, 'Videoaula dos mapas · My Weekend Routine · Body Actions (aulas 5 a 6)', 'I + ação (fim de semana) | Ações do corpo', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(36, 2, 9, 3, 'gravada', 2, 'Videoaula dos mapas · Move & Rest (aula 7)', 'go · come · travel · stay · rest', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(37, 2, 9, 3, 'ao_vivo', 1, 'Encontro ao vivo · My Weekend Routine (aula 5)', 'I + ação (fim de semana)', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(38, 2, 9, 3, 'ao_vivo', 2, 'Encontro ao vivo · Body Actions (aula 6)', 'Ações do corpo', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(39, 2, 9, 3, 'ao_vivo', 3, 'Encontro ao vivo · Move & Rest (aula 7)', 'go · come · travel · stay · rest', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(40, 2, 10, 4, 'gravada', 1, 'Videoaula dos mapas · With · In (aulas 8 a 9)', 'with | in', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(41, 2, 10, 4, 'gravada', 2, 'Videoaula dos mapas · To · Because (aulas 10 a 11)', 'to | because', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(42, 2, 10, 4, 'ao_vivo', 1, 'Encontro ao vivo · With · In (aulas 8 a 9)', 'with | in', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(43, 2, 10, 4, 'ao_vivo', 2, 'Encontro ao vivo · To (aula 10)', 'to', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(44, 2, 10, 4, 'ao_vivo', 3, 'Encontro ao vivo · Because (aula 11)', 'because', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(45, 2, 11, 5, 'gravada', 1, 'Videoaula dos mapas · Parts of the Day · At + Time · Teen × Ty (aulas 12 a 14)', 'in the morning · in the afternoon · at night | at + horário | números pelo uso real', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(46, 2, 11, 5, 'gravada', 2, 'Videoaula dos mapas · My… is… · Spell It (aulas 15 a 16)', 'My… is… | soletrar', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(47, 2, 11, 5, 'ao_vivo', 1, 'Encontro ao vivo · Parts of the Day · At + Time (aulas 12 a 13)', 'in the morning · in the afternoon · at night | at + horário', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(48, 2, 11, 5, 'ao_vivo', 2, 'Encontro ao vivo · Teen × Ty · My… is… (aulas 14 a 15)', 'números pelo uso real | My… is…', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(49, 2, 11, 5, 'ao_vivo', 3, 'Encontro ao vivo · Spell It (aula 16)', 'soletrar', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(50, 2, 12, 6, 'gravada', 1, 'Videoaula dos mapas · Are you? × Do you? · Is he? × Does he? (aulas 17 a 18)', 'Are you? × Do you? | Is he? × Does he?', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(51, 2, 12, 6, 'gravada', 2, 'Videoaula dos mapas · Where and How (aula 19)', 'to be no presente e no passado', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(52, 2, 12, 6, 'ao_vivo', 1, 'Encontro ao vivo · Are you? × Do you? (aula 17)', 'Are you? × Do you?', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(53, 2, 12, 6, 'ao_vivo', 2, 'Encontro ao vivo · Is he? × Does he? (aula 18)', 'Is he? × Does he?', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(54, 2, 12, 6, 'ao_vivo', 3, 'Encontro ao vivo · Where and How (aula 19)', 'to be no presente e no passado', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(55, 2, 12, 7, 'gravada', 1, 'Videoaula dos mapas · Was / Were × Did (aula 20)', 'Was / Were × Did', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(56, 2, 12, 7, 'gravada', 2, 'Videoaula dos mapas · Open Questions (aula 21)', 'When? What? Where? Who? Why? How?', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(57, 2, 12, 7, 'ao_vivo', 1, 'Encontro ao vivo · Was / Were × Did (aula 20)', 'Was / Were × Did', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(58, 2, 12, 7, 'ao_vivo', 2, 'Encontro ao vivo · Open Questions (aula 21)', 'When? What? Where? Who? Why? How?', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(59, 2, 12, 7, 'ao_vivo', 3, 'Encontro ao vivo · Frase inteira e cena inteira: Was / Were × Did · Open Questions', 'Was / Were × Did | When? What? Where? Who? Why? How?', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(60, 2, 13, 8, 'gravada', 1, 'Videoaula dos mapas · This is my… · Is he your…? (aulas 22 a 23)', 'This is my… | Is he your…?', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(61, 2, 13, 8, 'gravada', 2, 'Videoaula dos mapas · My mother works (aula 24)', 'terceira pessoa com -s', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(62, 2, 13, 8, 'ao_vivo', 1, 'Encontro ao vivo · This is my… (aula 22)', 'This is my…', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(63, 2, 13, 8, 'ao_vivo', 2, 'Encontro ao vivo · Is he your…? (aula 23)', 'Is he your…?', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(64, 2, 13, 8, 'ao_vivo', 3, 'Encontro ao vivo · My mother works (aula 24)', 'terceira pessoa com -s', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(65, 2, 14, 9, 'gravada', 1, 'Videoaula dos mapas · Will · Will you…? (aulas 25 a 26)', 'will | Will you…?', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(66, 2, 14, 9, 'gravada', 2, 'Videoaula dos mapas · I like to (aula 27)', 'I like to', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(67, 2, 14, 9, 'ao_vivo', 1, 'Encontro ao vivo · Will (aula 25)', 'will', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(68, 2, 14, 9, 'ao_vivo', 2, 'Encontro ao vivo · Will you…? (aula 26)', 'Will you…?', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(69, 2, 14, 9, 'ao_vivo', 3, 'Encontro ao vivo · I like to (aula 27)', 'I like to', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(70, 2, 14, 10, 'gravada', 1, 'Videoaula dos mapas · I have to · I need to (aulas 28 a 29)', 'I have to | I need to … because…', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(71, 2, 14, 10, 'gravada', 2, 'Videoaula dos mapas · Want · Prefer · Intend (aula 30)', 'I want to · I prefer to · I intend to', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(72, 2, 14, 10, 'ao_vivo', 1, 'Encontro ao vivo · I have to (aula 28)', 'I have to', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(73, 2, 14, 10, 'ao_vivo', 2, 'Encontro ao vivo · I need to (aula 29)', 'I need to … because…', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(74, 2, 14, 10, 'ao_vivo', 3, 'Encontro ao vivo · Want · Prefer · Intend (aula 30)', 'I want to · I prefer to · I intend to', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(75, 2, 15, 11, 'gravada', 1, 'Videoaula dos mapas · Do you like to…? · Will need to… (aulas 31 a 32)', 'Do / Does / Did + 2 ações | will + 2 ações', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(76, 2, 15, 11, 'gravada', 2, 'Videoaula dos mapas · Can · Should · Might… · I can go · Can I go? (aulas 33 a 34)', 'modais | modal na frase e na pergunta', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(77, 2, 15, 11, 'ao_vivo', 1, 'Encontro ao vivo · Do you like to…? · Will need to… (aulas 31 a 32)', 'Do / Does / Did + 2 ações | will + 2 ações', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(78, 2, 15, 11, 'ao_vivo', 2, 'Encontro ao vivo · Can · Should · Might… (aula 33)', 'modais', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(79, 2, 15, 11, 'ao_vivo', 3, 'Encontro ao vivo · I can go · Can I go? (aula 34)', 'modal na frase e na pergunta', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(80, 2, 16, 12, 'gravada', 1, 'Videoaula dos mapas · Not · Worked · Went (aulas 35 a 36)', 'don\'t · doesn\'t · didn\'t · won\'t | passado regular e irregular', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(81, 2, 16, 12, 'gravada', 2, 'Videoaula dos mapas · Working (aula 37)', 'to be + -ing', 'Falar em voz alta cada slide, pausar e responder quando pedido; no final, gravar 20 a 30 segundos de uma vez só, sem ler.'),
(82, 2, 16, 12, 'ao_vivo', 1, 'Encontro ao vivo · Not (aula 35)', 'don\'t · doesn\'t · didn\'t · won\'t', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(83, 2, 16, 12, 'ao_vivo', 2, 'Encontro ao vivo · Worked · Went (aula 36)', 'passado regular e irregular', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(84, 2, 16, 12, 'ao_vivo', 3, 'Encontro ao vivo · Working (aula 37)', 'to be + -ing', 'Repetir o mapa em voz alta 10 vezes por dia, por 2 dias; falar com quem convive; gravar um vídeo com a estrutura e algo a mais, de uma vez só.'),
(85, 3, 17, 1, 'ao_vivo', 1, 'Aula 01 · Quem é você em 2 minutos', 'Tell me about yourself.', 'Ouvir a pergunta, decodificar em português, organizar a resposta, responder em inglês por partes, aprofundar e gravar a resposta inteira de uma vez só.'),
(86, 3, 17, 1, 'ao_vivo', 2, 'Aula 02 · O que o entrevistador procura', 'Os sinais da pergunta e o scorecard', 'Ouvir a pergunta, decodificar em português, organizar a resposta, responder em inglês por partes, aprofundar e gravar a resposta inteira de uma vez só.'),
(87, 3, 18, 1, 'ao_vivo', 3, 'Aula 03 · Voz de Comando em português', 'What\'s the biggest challenge you\'ve faced as a manager?', 'Ouvir a pergunta, decodificar em português, organizar a resposta, responder em inglês por partes, aprofundar e gravar a resposta inteira de uma vez só.'),
(88, 3, 18, 2, 'ao_vivo', 1, 'Aula 04 · O seu banco de histórias', 'Tell me about a time…', 'Ouvir a pergunta, decodificar em português, organizar a resposta, responder em inglês por partes, aprofundar e gravar a resposta inteira de uma vez só.'),
(89, 3, 19, 2, 'ao_vivo', 2, 'Aula 05 · Por que você, aqui, agora', 'Why are you leaving your current job?', 'Ouvir a pergunta, decodificar em português, organizar a resposta, responder em inglês por partes, aprofundar e gravar a resposta inteira de uma vez só.'),
(90, 3, 19, 2, 'ao_vivo', 3, 'Aula 06 · Resultados com número', 'What\'s your biggest professional achievement?', 'Ouvir a pergunta, decodificar em português, organizar a resposta, responder em inglês por partes, aprofundar e gravar a resposta inteira de uma vez só.'),
(91, 3, 20, 3, 'ao_vivo', 1, 'Aula 07 · Liderar pessoas', 'How would you describe your leadership style?', 'Ouvir a pergunta, decodificar em português, organizar a resposta, responder em inglês por partes, aprofundar e gravar a resposta inteira de uma vez só.'),
(92, 3, 20, 3, 'ao_vivo', 2, 'Aula 08 · Discordar e influenciar', 'Tell me about a time you disagreed with your manager.', 'Ouvir a pergunta, decodificar em português, organizar a resposta, responder em inglês por partes, aprofundar e gravar a resposta inteira de uma vez só.'),
(93, 3, 20, 3, 'ao_vivo', 3, 'Aula 09 · Decidir, errar e se conhecer', 'What\'s your greatest weakness?', 'Ouvir a pergunta, decodificar em português, organizar a resposta, responder em inglês por partes, aprofundar e gravar a resposta inteira de uma vez só.'),
(94, 3, 20, 4, 'ao_vivo', 1, 'Aula 10 · Pensar em voz alta', 'What would you do in your first 90 days?', 'Ouvir a pergunta, decodificar em português, organizar a resposta, responder em inglês por partes, aprofundar e gravar a resposta inteira de uma vez só.'),
(95, 3, 20, 4, 'ao_vivo', 2, 'Aula 11 · Troca de língua e pressão', 'Let\'s continue in English.', 'Ouvir a pergunta, decodificar em português, organizar a resposta, responder em inglês por partes, aprofundar e gravar a resposta inteira de uma vez só.'),
(96, 3, 21, 4, 'ao_vivo', 3, 'Aula 12 · A simulação final', 'Do you have any questions for me?', 'Ouvir a pergunta, decodificar em português, organizar a resposta, responder em inglês por partes, aprofundar e gravar a resposta inteira de uma vez só.'),
(97, 4, 22, 1, 'ao_vivo', 1, 'Por que a comunicação falha: ruídos e autoconsciência', 'Filtragem e distorção · falta de escuta e feedback · ambiguidade', NULL),
(98, 4, 23, 2, 'ao_vivo', 1, 'Estilos de comunicação', 'Passivo · agressivo · passivo-agressivo · assertivo', NULL),
(99, 4, 24, 3, 'ao_vivo', 1, 'Os quatro pilares: inteligência emocional, escuta ativa, assertividade e CNV', 'Ouvir com intenção · parafrasear · perguntas abertas', NULL),
(100, 4, 25, 4, 'ao_vivo', 1, 'Fórmula da Clareza', 'Ação principal → resultado ou motivo → impacto final', NULL),
(101, 5, 26, 1, 'ao_vivo', 1, 'Aula 01 · O olhar e a troca de foco', NULL, NULL),
(102, 5, 26, 1, 'ao_vivo', 2, 'Aula 02 · A história por trás da voz', NULL, NULL),
(103, 5, 26, 2, 'ao_vivo', 1, 'Aula 03 · Postura corporal de empoderamento', NULL, NULL),
(104, 5, 26, 2, 'ao_vivo', 2, 'Aula 04 · A caminhada e presença espacial', NULL, NULL),
(105, 5, 26, 3, 'ao_vivo', 1, 'Aula 05 · Dicção, projeção vocal e clareza', NULL, NULL),
(106, 5, 26, 3, 'ao_vivo', 2, 'Aula 06 · O tom acolhedor de Minas', NULL, NULL),
(107, 5, 26, 4, 'ao_vivo', 1, 'Aula 07 · O gatilho da tradição e simplicidade', NULL, NULL),
(108, 5, 26, 4, 'ao_vivo', 2, 'Aula 08 · Ajuste de ruídos de fala', NULL, NULL),
(109, 5, 27, 5, 'ao_vivo', 1, 'Aula 09 · Gatilhos mentais', NULL, NULL),
(110, 5, 27, 5, 'ao_vivo', 2, 'Aula 10 · Gatilhos de relacionamento e proximidade', NULL, NULL),
(111, 5, 27, 6, 'ao_vivo', 1, 'Aula 11 · Gatilhos de decisão e confiança', NULL, NULL),
(112, 5, 27, 6, 'ao_vivo', 2, 'Aula 12 · Chamadas para ação diretas e naturais', NULL, NULL),
(113, 5, 28, 7, 'ao_vivo', 1, 'Aula 13 · Enquadramento, iluminação e cenário', NULL, NULL),
(114, 5, 28, 7, 'ao_vivo', 2, 'Aula 14 · O \"Espelho Digital\": atendimento simulado I', NULL, NULL),
(115, 5, 28, 8, 'ao_vivo', 1, 'Aula 15 · O \"Espelho Digital\": atendimento simulado II', NULL, NULL),
(116, 5, 28, 8, 'ao_vivo', 2, 'Aula 16 · Gravação do primeiro vídeo curto real', NULL, NULL),
(117, 5, 28, 9, 'ao_vivo', 1, 'Aula 17 · A quebra da barreira da postagem', NULL, NULL),
(118, 5, 28, 9, 'ao_vivo', 2, 'Aula 18 · Gravação de sequência de stories e reels', NULL, NULL),
(119, 5, 29, 10, 'ao_vivo', 1, 'Aula 19 · Estruturação dos bastidores para transmissões', NULL, NULL),
(120, 5, 29, 10, 'ao_vivo', 2, 'Aula 20 · Ensaio geral da primeira live', NULL, NULL),
(121, 5, 29, 11, 'ao_vivo', 1, 'Aula 21 · Execução da live-treino ao vivo', NULL, NULL),
(122, 5, 29, 11, 'ao_vivo', 2, 'Aula 22 · Avaliação da live e fechamento de vendas', NULL, NULL),
(123, 5, 29, 12, 'ao_vivo', 1, 'Aula 23 · Análise de métricas e evolução pessoal', NULL, NULL),
(124, 5, 29, 12, 'ao_vivo', 2, 'Aula 24 · Plano de autonomia e encerramento', NULL, NULL);

INSERT INTO `alunos` (`id`, `nome`, `email`, `telefone`, `nicho`, `data_inicio`, `contrato_link`, `ativo`, `data_inativacao`, `motivo_inativacao`, `curso_id`, `data_fim_prevista`, `nivel_inicial`, `nivel_alvo`, `cena_objetivo`, `data_cena`, `criado_em`) VALUES
(1, 'Carlos', 'carlos@gmail.com', '(19) 99999 9999', 'Medicina', '2026-11-30', 'https://www.google.com/', 1, NULL, NULL, 5, '2027-02-21', 'social', 'leadership', 'Realizar uma palestra no exterior', '2027-03-13', '2026-11-30 09:27:14'),
(2, 'Luiza', 'luiza@gmail.com', '(19) 99999 9999', 'Advocacia', '2026-11-30', 'https://www.google.com/', 1, NULL, NULL, 2, '2027-02-21', 'social', 'leadership', 'Atingir a fluencia', NULL, '2026-11-30 09:30:13'),
(3, 'Roberto', 'roberto@gmail.com', '(19) 99999 9999', 'Corretor', '2026-11-30', 'https://www.google.com/', 1, NULL, NULL, 4, '2026-12-27', 'profissional', 'leadership', 'Realizar a intermediação na compra de um imovel no exterior', '2027-01-02', '2026-11-30 09:32:56');

INSERT INTO `leads` (`id`, `nome`, `email`, `telefone`, `origem`, `nicho`, `status`, `observacao`, `aluno_id`, `criado_em`) VALUES
(1, 'Luciana', 'luciana@gmail.com', '(19) 99999 9999', 'Instagram', 'TI', 'em_contato', NULL, NULL, '2026-11-30 09:34:04'),
(2, 'Pedro', 'pedro@gmail.com', '(19) 99999 9999', 'Evento', 'Advocacia', 'novo', NULL, NULL, '2026-11-30 09:35:26');

INSERT INTO `materiais` (`id`, `aluno_id`, `curso_id`, `titulo`, `tipo`, `link`, `criado_em`) VALUES
(1, NULL, 1, 'E-book Inglês Indutivo (mapas das 37 aulas)', 'E-book', 'materiais/cursos/ingles-indutivo/Ebook_Ingles_Indutivo.pptx', '2026-11-30 09:22:51'),
(2, NULL, 1, 'Aula gravada 1 · Quem eu sou, o que eu faço e onde eu faço', 'PDF', 'materiais/cursos/ingles-indutivo/Aula_Gravada_1_Quem_eu_sou_o_que_eu_faco.pdf', '2026-11-30 09:22:51'),
(3, NULL, 2, 'E-book Inglês Indutivo (mapas das 37 aulas)', 'E-book', 'materiais/cursos/ingles-indutivo/Ebook_Ingles_Indutivo.pptx', '2026-11-30 09:22:51'),
(4, NULL, 2, 'Aula gravada 1 · Quem eu sou, o que eu faço e onde eu faço', 'PDF', 'materiais/cursos/ingles-indutivo/Aula_Gravada_1_Quem_eu_sou_o_que_eu_faco.pdf', '2026-11-30 09:22:52'),
(5, NULL, 3, 'E-book Entrevista de Liderança Bilíngue', 'E-book', 'materiais/cursos/entrevista-lideranca/Ebook_Entrevista_de_Lideranca_Bilingue.pdf', '2026-11-30 09:22:52'),
(6, NULL, 3, 'Slides Entrevista de Liderança Bilíngue (12 aulas)', 'Apresentação', 'materiais/cursos/entrevista-lideranca/Slides_Entrevista_de_Lideranca_Bilingue.pdf', '2026-11-30 09:22:52'),
(7, NULL, 4, 'E-book Comunicação Inteligente para a vida e para os negócios', 'E-book', 'materiais/cursos/comunicacao-inteligente/Ebook_Comunicacao_Inteligente.pdf', '2026-11-30 09:22:52'),
(8, NULL, 5, 'Comunicação Magnética: base das 24 aulas', 'PDF', 'materiais/cursos/comunicacao-magnetica/Comunicacao_Magnetica_base_das_aulas.pdf', '2026-11-30 09:22:52');

INSERT INTO `aulas_gravadas` (`id`, `aluno_id`, `curso_id`, `titulo`, `link`, `data_aula`) VALUES
(1, NULL, 1, 'Aula gravada 1 · Falando sobre você (referência: produtor de vídeo, fabricante de brindes e produtor audiovisual)', 'https://youtu.be/TOQSopm63hs', '2026-11-11'),
(2, NULL, 1, 'Aula gravada 2 · Falando sobre o que você faz (referência: produtor de vídeo, fabricante de brindes e produtor audiovisual)', 'https://youtu.be/oX9kUBbv1t8', '2026-11-11'),
(3, NULL, 1, 'Exemplo de aula online · iniciante', 'https://youtu.be/5aABmNVqbrQ', '2026-11-30'),
(4, NULL, 2, 'Aula gravada 1 · Falando sobre você (referência: produtor de vídeo, fabricante de brindes e produtor audiovisual)', 'https://youtu.be/TOQSopm63hs', '2026-11-11'),
(5, NULL, 2, 'Aula gravada 2 · Falando sobre o que você faz (referência: produtor de vídeo, fabricante de brindes e produtor audiovisual)', 'https://youtu.be/oX9kUBbv1t8', '2026-11-11'),
(6, NULL, 2, 'Exemplo de aula online · iniciante', 'https://youtu.be/5aABmNVqbrQ', '2026-11-30');

INSERT INTO `etapas_curso` (`id`, `aluno_id`, `titulo`, `ordem`, `semana`, `tipo`, `modulo`, `data_prevista`, `status`, `data_conclusao`) VALUES
(1, 1, 'Aula 01 · O olhar e a troca de foco', 151, 1, 'ao_vivo', 'A mudança de dentro para fora', '2026-11-30', 'pendente', NULL),
(2, 1, 'Aula 02 · A história por trás da voz', 152, 1, 'ao_vivo', 'A mudança de dentro para fora', '2026-11-30', 'pendente', NULL),
(3, 1, 'Aula 03 · Postura corporal de empoderamento', 251, 2, 'ao_vivo', 'A mudança de dentro para fora', '2026-12-07', 'pendente', NULL),
(4, 1, 'Aula 04 · A caminhada e presença espacial', 252, 2, 'ao_vivo', 'A mudança de dentro para fora', '2026-12-07', 'pendente', NULL),
(5, 1, 'Aula 05 · Dicção, projeção vocal e clareza', 351, 3, 'ao_vivo', 'A mudança de dentro para fora', '2026-12-14', 'pendente', NULL),
(6, 1, 'Aula 06 · O tom acolhedor de Minas', 352, 3, 'ao_vivo', 'A mudança de dentro para fora', '2026-12-14', 'pendente', NULL),
(7, 1, 'Aula 07 · O gatilho da tradição e simplicidade', 451, 4, 'ao_vivo', 'A mudança de dentro para fora', '2026-12-21', 'pendente', NULL),
(8, 1, 'Aula 08 · Ajuste de ruídos de fala', 452, 4, 'ao_vivo', 'A mudança de dentro para fora', '2026-12-21', 'pendente', NULL),
(9, 1, 'Aula 09 · Gatilhos mentais', 551, 5, 'ao_vivo', 'A arte da fala intencional', '2026-12-28', 'pendente', NULL),
(10, 1, 'Aula 10 · Gatilhos de relacionamento e proximidade', 552, 5, 'ao_vivo', 'A arte da fala intencional', '2026-12-28', 'pendente', NULL),
(11, 1, 'Aula 11 · Gatilhos de decisão e confiança', 651, 6, 'ao_vivo', 'A arte da fala intencional', '2027-01-04', 'pendente', NULL),
(12, 1, 'Aula 12 · Chamadas para ação diretas e naturais', 652, 6, 'ao_vivo', 'A arte da fala intencional', '2027-01-04', 'pendente', NULL),
(13, 1, 'Aula 13 · Enquadramento, iluminação e cenário', 751, 7, 'ao_vivo', 'Treino prático guiado no chão de loja', '2027-01-11', 'pendente', NULL),
(14, 1, 'Aula 14 · O \"Espelho Digital\": atendimento simulado I', 752, 7, 'ao_vivo', 'Treino prático guiado no chão de loja', '2027-01-11', 'pendente', NULL),
(15, 1, 'Aula 15 · O \"Espelho Digital\": atendimento simulado II', 851, 8, 'ao_vivo', 'Treino prático guiado no chão de loja', '2027-01-18', 'pendente', NULL),
(16, 1, 'Aula 16 · Gravação do primeiro vídeo curto real', 852, 8, 'ao_vivo', 'Treino prático guiado no chão de loja', '2027-01-18', 'pendente', NULL),
(17, 1, 'Aula 17 · A quebra da barreira da postagem', 951, 9, 'ao_vivo', 'Treino prático guiado no chão de loja', '2027-01-25', 'pendente', NULL),
(18, 1, 'Aula 18 · Gravação de sequência de stories e reels', 952, 9, 'ao_vivo', 'Treino prático guiado no chão de loja', '2027-01-25', 'pendente', NULL),
(19, 1, 'Aula 19 · Estruturação dos bastidores para transmissões', 1051, 10, 'ao_vivo', 'Ensaio de live, metrificação e autonomia', '2027-02-01', 'pendente', NULL),
(20, 1, 'Aula 20 · Ensaio geral da primeira live', 1052, 10, 'ao_vivo', 'Ensaio de live, metrificação e autonomia', '2027-02-01', 'pendente', NULL),
(21, 1, 'Aula 21 · Execução da live-treino ao vivo', 1151, 11, 'ao_vivo', 'Ensaio de live, metrificação e autonomia', '2027-02-08', 'pendente', NULL),
(22, 1, 'Aula 22 · Avaliação da live e fechamento de vendas', 1152, 11, 'ao_vivo', 'Ensaio de live, metrificação e autonomia', '2027-02-08', 'pendente', NULL),
(23, 1, 'Aula 23 · Análise de métricas e evolução pessoal', 1251, 12, 'ao_vivo', 'Ensaio de live, metrificação e autonomia', '2027-02-15', 'pendente', NULL),
(24, 1, 'Aula 24 · Plano de autonomia e encerramento', 1252, 12, 'ao_vivo', 'Ensaio de live, metrificação e autonomia', '2027-02-15', 'pendente', NULL),
(32, 2, 'Aula gravada 1 · Parte 1: I\'m, quem eu sou e onde eu estou (mapas 1 a 6)', 101, 1, 'gravada', 'Fase 1 · Quem eu sou e o que eu faço', '2026-11-30', 'pendente', NULL),
(33, 2, 'Aula gravada 1 · Parte 2: o que eu faço, onde e para quem (mapas 7 a 13)', 102, 1, 'gravada', 'Fase 1 · Quem eu sou e o que eu faço', '2026-11-30', 'pendente', NULL),
(34, 2, 'Encontro ao vivo · I\'m… (aula 1)', 151, 1, 'ao_vivo', 'Fase 1 · Quem eu sou e o que eu faço', '2026-11-30', 'pendente', NULL),
(35, 2, 'Encontro ao vivo · He\'s · She\'s (aula 2)', 152, 1, 'ao_vivo', 'Fase 1 · Quem eu sou e o que eu faço', '2026-11-30', 'pendente', NULL),
(36, 2, 'Encontro ao vivo · Frase inteira e cena inteira: I\'m… · He\'s · She\'s', 153, 1, 'ao_vivo', 'Fase 1 · Quem eu sou e o que eu faço', '2026-11-30', 'pendente', NULL),
(37, 2, 'Videoaula dos mapas · My Day (aula 3)', 201, 2, 'gravada', 'Fase 1 · Quem eu sou e o que eu faço', '2026-12-07', 'pendente', NULL),
(38, 2, 'Videoaula dos mapas · My Job Routine (aula 4)', 202, 2, 'gravada', 'Fase 1 · Quem eu sou e o que eu faço', '2026-12-07', 'pendente', NULL),
(39, 2, 'Encontro ao vivo · My Day (aula 3)', 251, 2, 'ao_vivo', 'Fase 1 · Quem eu sou e o que eu faço', '2026-12-07', 'pendente', NULL),
(40, 2, 'Encontro ao vivo · My Job Routine (aula 4)', 252, 2, 'ao_vivo', 'Fase 1 · Quem eu sou e o que eu faço', '2026-12-07', 'pendente', NULL),
(41, 2, 'Encontro ao vivo · Frase inteira e cena inteira: My Day · My Job Routine', 253, 2, 'ao_vivo', 'Fase 1 · Quem eu sou e o que eu faço', '2026-12-07', 'pendente', NULL),
(42, 2, 'Videoaula dos mapas · My Weekend Routine · Body Actions (aulas 5 a 6)', 301, 3, 'gravada', 'Fase 1 · Quem eu sou e o que eu faço', '2026-12-14', 'pendente', NULL),
(43, 2, 'Videoaula dos mapas · Move & Rest (aula 7)', 302, 3, 'gravada', 'Fase 1 · Quem eu sou e o que eu faço', '2026-12-14', 'pendente', NULL),
(44, 2, 'Encontro ao vivo · My Weekend Routine (aula 5)', 351, 3, 'ao_vivo', 'Fase 1 · Quem eu sou e o que eu faço', '2026-12-14', 'pendente', NULL),
(45, 2, 'Encontro ao vivo · Body Actions (aula 6)', 352, 3, 'ao_vivo', 'Fase 1 · Quem eu sou e o que eu faço', '2026-12-14', 'pendente', NULL),
(46, 2, 'Encontro ao vivo · Move & Rest (aula 7)', 353, 3, 'ao_vivo', 'Fase 1 · Quem eu sou e o que eu faço', '2026-12-14', 'pendente', NULL),
(47, 2, 'Videoaula dos mapas · With · In (aulas 8 a 9)', 401, 4, 'gravada', 'Fase 2 · Com quem, onde, para onde e por quê', '2026-12-21', 'pendente', NULL),
(48, 2, 'Videoaula dos mapas · To · Because (aulas 10 a 11)', 402, 4, 'gravada', 'Fase 2 · Com quem, onde, para onde e por quê', '2026-12-21', 'pendente', NULL),
(49, 2, 'Encontro ao vivo · With · In (aulas 8 a 9)', 451, 4, 'ao_vivo', 'Fase 2 · Com quem, onde, para onde e por quê', '2026-12-21', 'pendente', NULL),
(50, 2, 'Encontro ao vivo · To (aula 10)', 452, 4, 'ao_vivo', 'Fase 2 · Com quem, onde, para onde e por quê', '2026-12-21', 'pendente', NULL),
(51, 2, 'Encontro ao vivo · Because (aula 11)', 453, 4, 'ao_vivo', 'Fase 2 · Com quem, onde, para onde e por quê', '2026-12-21', 'pendente', NULL),
(52, 2, 'Videoaula dos mapas · Parts of the Day · At + Time · Teen × Ty (aulas 12 a 14)', 501, 5, 'gravada', 'Fases 3 e 4 · Quando, números e dados pessoais', '2026-12-28', 'pendente', NULL),
(53, 2, 'Videoaula dos mapas · My… is… · Spell It (aulas 15 a 16)', 502, 5, 'gravada', 'Fases 3 e 4 · Quando, números e dados pessoais', '2026-12-28', 'pendente', NULL),
(54, 2, 'Encontro ao vivo · Parts of the Day · At + Time (aulas 12 a 13)', 551, 5, 'ao_vivo', 'Fases 3 e 4 · Quando, números e dados pessoais', '2026-12-28', 'pendente', NULL),
(55, 2, 'Encontro ao vivo · Teen × Ty · My… is… (aulas 14 a 15)', 552, 5, 'ao_vivo', 'Fases 3 e 4 · Quando, números e dados pessoais', '2026-12-28', 'pendente', NULL),
(56, 2, 'Encontro ao vivo · Spell It (aula 16)', 553, 5, 'ao_vivo', 'Fases 3 e 4 · Quando, números e dados pessoais', '2026-12-28', 'pendente', NULL),
(57, 2, 'Videoaula dos mapas · Are you? × Do you? · Is he? × Does he? (aulas 17 a 18)', 601, 6, 'gravada', 'Fase 5 · Perguntas', '2027-01-04', 'pendente', NULL),
(58, 2, 'Videoaula dos mapas · Where and How (aula 19)', 602, 6, 'gravada', 'Fase 5 · Perguntas', '2027-01-04', 'pendente', NULL),
(59, 2, 'Encontro ao vivo · Are you? × Do you? (aula 17)', 651, 6, 'ao_vivo', 'Fase 5 · Perguntas', '2027-01-04', 'pendente', NULL),
(60, 2, 'Encontro ao vivo · Is he? × Does he? (aula 18)', 652, 6, 'ao_vivo', 'Fase 5 · Perguntas', '2027-01-04', 'pendente', NULL),
(61, 2, 'Encontro ao vivo · Where and How (aula 19)', 653, 6, 'ao_vivo', 'Fase 5 · Perguntas', '2027-01-04', 'pendente', NULL),
(62, 2, 'Videoaula dos mapas · Was / Were × Did (aula 20)', 701, 7, 'gravada', 'Fase 5 · Perguntas', '2027-01-11', 'pendente', NULL),
(63, 2, 'Videoaula dos mapas · Open Questions (aula 21)', 702, 7, 'gravada', 'Fase 5 · Perguntas', '2027-01-11', 'pendente', NULL),
(64, 2, 'Encontro ao vivo · Was / Were × Did (aula 20)', 751, 7, 'ao_vivo', 'Fase 5 · Perguntas', '2027-01-11', 'pendente', NULL),
(65, 2, 'Encontro ao vivo · Open Questions (aula 21)', 752, 7, 'ao_vivo', 'Fase 5 · Perguntas', '2027-01-11', 'pendente', NULL),
(66, 2, 'Encontro ao vivo · Frase inteira e cena inteira: Was / Were × Did · Open Questions', 753, 7, 'ao_vivo', 'Fase 5 · Perguntas', '2027-01-11', 'pendente', NULL),
(67, 2, 'Videoaula dos mapas · This is my… · Is he your…? (aulas 22 a 23)', 801, 8, 'gravada', 'Fase 6 · As pessoas da minha vida', '2027-01-18', 'pendente', NULL),
(68, 2, 'Videoaula dos mapas · My mother works (aula 24)', 802, 8, 'gravada', 'Fase 6 · As pessoas da minha vida', '2027-01-18', 'pendente', NULL),
(69, 2, 'Encontro ao vivo · This is my… (aula 22)', 851, 8, 'ao_vivo', 'Fase 6 · As pessoas da minha vida', '2027-01-18', 'pendente', NULL),
(70, 2, 'Encontro ao vivo · Is he your…? (aula 23)', 852, 8, 'ao_vivo', 'Fase 6 · As pessoas da minha vida', '2027-01-18', 'pendente', NULL),
(71, 2, 'Encontro ao vivo · My mother works (aula 24)', 853, 8, 'ao_vivo', 'Fase 6 · As pessoas da minha vida', '2027-01-18', 'pendente', NULL),
(72, 2, 'Videoaula dos mapas · Will · Will you…? (aulas 25 a 26)', 901, 9, 'gravada', 'Fases 7 e 8 · O futuro e ideias com duas ações', '2027-01-25', 'pendente', NULL),
(73, 2, 'Videoaula dos mapas · I like to (aula 27)', 902, 9, 'gravada', 'Fases 7 e 8 · O futuro e ideias com duas ações', '2027-01-25', 'pendente', NULL),
(74, 2, 'Encontro ao vivo · Will (aula 25)', 951, 9, 'ao_vivo', 'Fases 7 e 8 · O futuro e ideias com duas ações', '2027-01-25', 'pendente', NULL),
(75, 2, 'Encontro ao vivo · Will you…? (aula 26)', 952, 9, 'ao_vivo', 'Fases 7 e 8 · O futuro e ideias com duas ações', '2027-01-25', 'pendente', NULL),
(76, 2, 'Encontro ao vivo · I like to (aula 27)', 953, 9, 'ao_vivo', 'Fases 7 e 8 · O futuro e ideias com duas ações', '2027-01-25', 'pendente', NULL),
(77, 2, 'Videoaula dos mapas · I have to · I need to (aulas 28 a 29)', 1001, 10, 'gravada', 'Fases 7 e 8 · O futuro e ideias com duas ações', '2027-02-01', 'pendente', NULL),
(78, 2, 'Videoaula dos mapas · Want · Prefer · Intend (aula 30)', 1002, 10, 'gravada', 'Fases 7 e 8 · O futuro e ideias com duas ações', '2027-02-01', 'pendente', NULL),
(79, 2, 'Encontro ao vivo · I have to (aula 28)', 1051, 10, 'ao_vivo', 'Fases 7 e 8 · O futuro e ideias com duas ações', '2027-02-01', 'pendente', NULL),
(80, 2, 'Encontro ao vivo · I need to (aula 29)', 1052, 10, 'ao_vivo', 'Fases 7 e 8 · O futuro e ideias com duas ações', '2027-02-01', 'pendente', NULL),
(81, 2, 'Encontro ao vivo · Want · Prefer · Intend (aula 30)', 1053, 10, 'ao_vivo', 'Fases 7 e 8 · O futuro e ideias com duas ações', '2027-02-01', 'pendente', NULL),
(82, 2, 'Videoaula dos mapas · Do you like to…? · Will need to… (aulas 31 a 32)', 1101, 11, 'gravada', 'Fases 8 e 9 · Duas ações e ações em modos diferentes', '2027-02-08', 'pendente', NULL),
(83, 2, 'Videoaula dos mapas · Can · Should · Might… · I can go · Can I go? (aulas 33 a 34)', 1102, 11, 'gravada', 'Fases 8 e 9 · Duas ações e ações em modos diferentes', '2027-02-08', 'pendente', NULL),
(84, 2, 'Encontro ao vivo · Do you like to…? · Will need to… (aulas 31 a 32)', 1151, 11, 'ao_vivo', 'Fases 8 e 9 · Duas ações e ações em modos diferentes', '2027-02-08', 'pendente', NULL),
(85, 2, 'Encontro ao vivo · Can · Should · Might… (aula 33)', 1152, 11, 'ao_vivo', 'Fases 8 e 9 · Duas ações e ações em modos diferentes', '2027-02-08', 'pendente', NULL),
(86, 2, 'Encontro ao vivo · I can go · Can I go? (aula 34)', 1153, 11, 'ao_vivo', 'Fases 8 e 9 · Duas ações e ações em modos diferentes', '2027-02-08', 'pendente', NULL),
(87, 2, 'Videoaula dos mapas · Not · Worked · Went (aulas 35 a 36)', 1201, 12, 'gravada', 'Fase 10 · Negar e transformar', '2027-02-15', 'pendente', NULL),
(88, 2, 'Videoaula dos mapas · Working (aula 37)', 1202, 12, 'gravada', 'Fase 10 · Negar e transformar', '2027-02-15', 'pendente', NULL),
(89, 2, 'Encontro ao vivo · Not (aula 35)', 1251, 12, 'ao_vivo', 'Fase 10 · Negar e transformar', '2027-02-15', 'pendente', NULL),
(90, 2, 'Encontro ao vivo · Worked · Went (aula 36)', 1252, 12, 'ao_vivo', 'Fase 10 · Negar e transformar', '2027-02-15', 'pendente', NULL),
(91, 2, 'Encontro ao vivo · Working (aula 37)', 1253, 12, 'ao_vivo', 'Fase 10 · Negar e transformar', '2027-02-15', 'pendente', NULL),
(95, 3, 'Por que a comunicação falha: ruídos e autoconsciência', 151, 1, 'ao_vivo', 'Por que a comunicação falha', '2026-11-30', 'pendente', NULL),
(96, 3, 'Estilos de comunicação', 251, 2, 'ao_vivo', 'Estilos de comunicação', '2026-12-07', 'pendente', NULL),
(97, 3, 'Os quatro pilares: inteligência emocional, escuta ativa, assertividade e CNV', 351, 3, 'ao_vivo', 'Os quatro pilares da Comunicação Inteligente', '2026-12-14', 'pendente', NULL),
(98, 3, 'Fórmula da Clareza', 451, 4, 'ao_vivo', 'Fórmula da Clareza', '2026-12-21', 'pendente', NULL);

INSERT INTO `agendamentos` (`id`, `tipo`, `aluno_id`, `lead_id`, `data_aula`, `hora_inicio`, `hora_fim`, `horario_nobre`, `status`, `motivo_cancelamento`, `cancelado_em`, `agendamento_origem_id`, `observacao`, `criado_em`) VALUES
(1, 'aula', 2, NULL, '2026-12-01', '10:00:00', '10:50:00', 0, 'agendada', NULL, NULL, NULL, NULL, '2026-11-30 09:36:04'),
(2, 'entrevista', NULL, 1, '2026-12-01', '20:00:00', '20:50:00', 1, 'agendada', NULL, NULL, NULL, NULL, '2026-11-30 09:36:40'),
(3, 'aula', 3, NULL, '2026-12-02', '08:00:00', '08:50:00', 0, 'agendada', NULL, NULL, NULL, NULL, '2026-11-30 09:37:37'),
(4, 'aula', 1, NULL, '2026-12-03', '14:00:00', '14:50:00', 0, 'agendada', NULL, NULL, NULL, NULL, '2026-11-30 09:38:39'),
(5, 'aula', 3, NULL, '2026-11-30', '15:00:00', '15:50:00', 0, 'agendada', NULL, NULL, NULL, NULL, '2026-11-30 09:39:06'),
(6, 'aula', 2, NULL, '2026-12-02', '14:00:00', '14:50:00', 0, 'agendada', NULL, NULL, NULL, NULL, '2026-11-30 09:40:23'),
(7, 'aula', 2, NULL, '2026-12-04', '13:00:00', '13:50:00', 0, 'agendada', NULL, NULL, NULL, NULL, '2026-11-30 09:40:48'),
(8, 'entrevista', NULL, 2, '2026-12-04', '14:00:00', '14:50:00', 0, 'agendada', NULL, NULL, NULL, NULL, '2026-11-30 09:41:31');

INSERT INTO `financeiro` (`id`, `aluno_id`, `descricao`, `valor`, `vencimento`, `status`, `data_pagamento`, `forma_pagamento`) VALUES
(1, 1, 'Parcela 1/3', 568.90, '2026-12-10', 'pago', '2026-11-30', 'Cartão'),
(2, 1, 'Parcela 2/3', 568.90, '2027-01-10', 'pendente', NULL, NULL),
(3, 1, 'Parcela 3/3', 568.90, '2027-02-10', 'pendente', NULL, NULL),
(4, 2, 'Parcela 1/3', 568.90, '2026-12-08', 'pago', '2026-11-30', 'Pix'),
(5, 2, 'Parcela 2/3', 568.90, '2027-01-08', 'pendente', NULL, NULL),
(6, 2, 'Parcela 3/3', 568.90, '2027-02-08', 'pendente', NULL, NULL),
(8, 3, 'Mensalidade', 568.90, '2026-11-20', 'atrasado', NULL, NULL);

COMMIT;

ALTER TABLE `alunos` AUTO_INCREMENT = 4;
ALTER TABLE `curso_aulas_modelo` AUTO_INCREMENT = 125;
ALTER TABLE `curso_modulos` AUTO_INCREMENT = 30;
ALTER TABLE `etapas_curso` AUTO_INCREMENT = 102;
ALTER TABLE `leads` AUTO_INCREMENT = 3;
ALTER TABLE `logs_acesso` AUTO_INCREMENT = 7;
ALTER TABLE `usuarios` AUTO_INCREMENT = 2;

SET SESSION sql_mode = @LUVIA_OLD_SQL_MODE;
