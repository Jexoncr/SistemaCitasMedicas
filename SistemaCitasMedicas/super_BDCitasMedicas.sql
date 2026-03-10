


-- =============================
-- 1) DDL (Base de datos y tablas)
-- =============================

/* Crear base de datos si no existe */
IF DB_ID('BDCitasMedicas') IS NULL
BEGIN
    CREATE DATABASE BDCitasMedicas;
END
GO

USE BDCitasMedicas;
GO

/* Limpieza idempotente (orden respetando dependencias) */
IF OBJECT_ID('dbo.tbMedicoEspecialidad','U') IS NOT NULL DROP TABLE dbo.tbMedicoEspecialidad;
IF OBJECT_ID('dbo.tbHorarioMedico','U')        IS NOT NULL DROP TABLE dbo.tbHorarioMedico;
IF OBJECT_ID('dbo.tbCita','U')                 IS NOT NULL DROP TABLE dbo.tbCita;
IF OBJECT_ID('dbo.tbErrorLog','U')             IS NOT NULL DROP TABLE dbo.tbErrorLog;
IF OBJECT_ID('dbo.tbMedico','U')               IS NOT NULL DROP TABLE dbo.tbMedico;
IF OBJECT_ID('dbo.tbEspecialidad','U')         IS NOT NULL DROP TABLE dbo.tbEspecialidad;
IF OBJECT_ID('dbo.tbUsuario','U')              IS NOT NULL DROP TABLE dbo.tbUsuario;
IF OBJECT_ID('dbo.tbPerfil','U')               IS NOT NULL DROP TABLE dbo.tbPerfil;
GO

/* Perfiles / Roles */
CREATE TABLE dbo.tbPerfil(
    ConsecutivoPerfil INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbPerfil PRIMARY KEY,
    Nombre            NVARCHAR(30) NOT NULL CONSTRAINT UQ_tbPerfil_Nombre UNIQUE
);
GO

/* Usuarios (Admin/Doctor/Paciente) */
CREATE TABLE dbo.tbUsuario(
    ConsecutivoUsuario INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbUsuario PRIMARY KEY,
    Identificacion     NVARCHAR(25)  NOT NULL,
    Nombre             NVARCHAR(120) NOT NULL,
    CorreoElectronico  NVARCHAR(150) NOT NULL,
    Contrasenna        NVARCHAR(100) NOT NULL, -- Texto plano por consigna
    Estado             BIT           NOT NULL CONSTRAINT DF_tbUsuario_Estado DEFAULT(1),
    ConsecutivoPerfil  INT           NOT NULL CONSTRAINT FK_tbUsuario_tbPerfil REFERENCES dbo.tbPerfil(ConsecutivoPerfil)
);
GO
ALTER TABLE dbo.tbUsuario ADD CONSTRAINT UQ_tbUsuario_Correo         UNIQUE (CorreoElectronico);
ALTER TABLE dbo.tbUsuario ADD CONSTRAINT UQ_tbUsuario_Identificacion UNIQUE (Identificacion);
GO

/* M�dicos (v�nculo obligatorio 1:1 con usuario de perfil Doctor) */
CREATE TABLE dbo.tbMedico(
    ConsecutivoMedico  INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbMedico PRIMARY KEY,
    Nombre             NVARCHAR(120) NOT NULL,
    Identificacion     NVARCHAR(25)  NOT NULL,
    Correo             NVARCHAR(150) NOT NULL,
    Estado             BIT           NOT NULL CONSTRAINT DF_tbMedico_Estado DEFAULT(1),
    ConsecutivoUsuario INT           NOT NULL CONSTRAINT FK_tbMedico_Usuario REFERENCES dbo.tbUsuario(ConsecutivoUsuario)
);
GO
ALTER TABLE dbo.tbMedico ADD CONSTRAINT UQ_tbMedico_Identificacion     UNIQUE (Identificacion);
ALTER TABLE dbo.tbMedico ADD CONSTRAINT UQ_tbMedico_Correo             UNIQUE (Correo);
ALTER TABLE dbo.tbMedico ADD CONSTRAINT UQ_tbMedico_ConsecutivoUsuario UNIQUE (ConsecutivoUsuario);
GO

/* Especialidades (cat�logo) */
CREATE TABLE dbo.tbEspecialidad(
    ConsecutivoEspecialidad INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbEspecialidad PRIMARY KEY,
    Nombre                  NVARCHAR(120) NOT NULL CONSTRAINT UQ_tbEspecialidad_Nombre UNIQUE,
    Estado                  BIT NOT NULL CONSTRAINT DF_tbEspecialidad_Estado DEFAULT(1)
);
GO

/* Relaci�n N:N M�dico-Especialidad */
CREATE TABLE dbo.tbMedicoEspecialidad(
    ConsecutivoMedico       INT NOT NULL CONSTRAINT FK_tbME_Medico       REFERENCES dbo.tbMedico(ConsecutivoMedico),
    ConsecutivoEspecialidad INT NOT NULL CONSTRAINT FK_tbME_Especialidad REFERENCES dbo.tbEspecialidad(ConsecutivoEspecialidad),
    CONSTRAINT PK_tbMedicoEspecialidad PRIMARY KEY (ConsecutivoMedico, ConsecutivoEspecialidad)
);
GO

/* Horarios del M�dico (ventanas de atenci�n) */
CREATE TABLE dbo.tbHorarioMedico(
    ConsecutivoHorario INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbHorarioMedico PRIMARY KEY,
    ConsecutivoMedico  INT NOT NULL CONSTRAINT FK_tbHorarioMedico_Medico REFERENCES dbo.tbMedico(ConsecutivoMedico),
    DiaSemana          TINYINT NOT NULL,         -- 1=Lunes ... 7=Domingo
    HoraInicio         TIME(0) NOT NULL,
    HoraFin            TIME(0) NOT NULL,
    CONSTRAINT CK_tbHorarioMedico_Dia   CHECK (DiaSemana BETWEEN 1 AND 7),
    CONSTRAINT CK_tbHorarioMedico_Rango CHECK (HoraFin > HoraInicio)
);
GO
CREATE INDEX IX_tbHorarioMedico_Medico_Dia ON dbo.tbHorarioMedico(ConsecutivoMedico, DiaSemana, HoraInicio, HoraFin);
GO

/* Citas */
CREATE TABLE dbo.tbCita(
    ConsecutivoCita     INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbCita PRIMARY KEY,
    ConsecutivoPaciente INT NOT NULL CONSTRAINT FK_tbCita_Paciente REFERENCES dbo.tbUsuario(ConsecutivoUsuario),
    ConsecutivoMedico   INT NOT NULL CONSTRAINT FK_tbCita_Medico   REFERENCES dbo.tbMedico(ConsecutivoMedico),
    Fecha               DATE    NOT NULL,
    HoraInicio          TIME(0) NOT NULL,
    HoraFin             TIME(0) NOT NULL,
    Estado              NVARCHAR(20) NOT NULL,
    Observaciones       NVARCHAR(500) NULL,
    CONSTRAINT CK_tbCita_Rango CHECK (HoraFin > HoraInicio)
);
GO
/* Estados v�lidos de la cita: Programada, Reprogramada, Completada, Cancelada */
ALTER TABLE dbo.tbCita
  ADD CONSTRAINT CK_tbCita_Estado
      CHECK (Estado IN (N'Programada', N'Reprogramada', N'Completada', N'Cancelada'));
GO
ALTER TABLE dbo.tbCita
  ADD CONSTRAINT DF_tbCita_Estado DEFAULT (N'Programada') FOR Estado;
GO
CREATE INDEX IX_tbCita_Medico_Fecha ON dbo.tbCita(ConsecutivoMedico, Fecha, HoraInicio, HoraFin);
GO

/* Bit�cora de errores */
CREATE TABLE dbo.tbErrorLog(
    Id          INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbErrorLog PRIMARY KEY,
    FechaHora   DATETIME2(0) NOT NULL CONSTRAINT DF_tbErrorLog_FechaHora DEFAULT (SYSUTCDATETIME()),
    UsuarioId   INT NULL CONSTRAINT FK_tbErrorLog_Usuario REFERENCES dbo.tbUsuario(ConsecutivoUsuario),
    Area        NVARCHAR(50)  NULL,
    Controlador NVARCHAR(50)  NULL,
    Accion      NVARCHAR(50)  NULL,
    Mensaje     NVARCHAR(MAX) NOT NULL,
    StackTrace  NVARCHAR(MAX) NULL,
    DataJson    NVARCHAR(MAX) NULL
);
GO


-- =============================
-- 2) Indexes adicionales
-- =============================

USE BDCitasMedicas;
GO

/* Mis Citas (Paciente) por fecha */
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes 
    WHERE name = N'IX_tbCita_Paciente_Fecha' AND object_id = OBJECT_ID(N'dbo.tbCita')
)
BEGIN
    CREATE INDEX IX_tbCita_Paciente_Fecha
      ON dbo.tbCita (ConsecutivoPaciente, Fecha);
END
GO

/* Listar m�dicos por especialidad */
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes 
    WHERE name = N'IX_tbMedicoEspecialidad_Especialidad' AND object_id = OBJECT_ID(N'dbo.tbMedicoEspecialidad')
)
BEGIN
    CREATE INDEX IX_tbMedicoEspecialidad_Especialidad
      ON dbo.tbMedicoEspecialidad (ConsecutivoEspecialidad);
END
GO

/* Filtros por rol/perfil en usuarios */
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes 
    WHERE name = N'IX_tbUsuario_Perfil' AND object_id = OBJECT_ID(N'dbo.tbUsuario')
)
BEGIN
    CREATE INDEX IX_tbUsuario_Perfil
      ON dbo.tbUsuario (ConsecutivoPerfil);
END
GO


-- =============================
-- 3) Inserts (datos semilla)
-- =============================

USE BDCitasMedicas;
GO

/* 1) Perfiles fijos por nombre */
INSERT INTO dbo.tbPerfil (Nombre)
VALUES (N'Admin'), (N'Doctor'), (N'Paciente');
GO

/* 2) Usuarios de prueba (texto plano por consigna) */
INSERT INTO dbo.tbUsuario (Identificacion, Nombre, CorreoElectronico, Contrasenna, Estado, ConsecutivoPerfil)
SELECT N'ADM-001', N'Administrador',  N'admin@cm.test',    N'Admin123', 1, p.ConsecutivoPerfil
FROM dbo.tbPerfil p WHERE p.Nombre = N'Admin';

INSERT INTO dbo.tbUsuario (Identificacion, Nombre, CorreoElectronico, Contrasenna, Estado, ConsecutivoPerfil)
SELECT N'DOC-001', N'Dr. House',      N'drhouse@cm.test',  N'Doc12345', 1, p.ConsecutivoPerfil
FROM dbo.tbPerfil p WHERE p.Nombre = N'Doctor';

INSERT INTO dbo.tbUsuario (Identificacion, Nombre, CorreoElectronico, Contrasenna, Estado, ConsecutivoPerfil)
SELECT N'PAC-001', N'Juan Paciente',  N'paciente@cm.test', N'Pac12345', 1, p.ConsecutivoPerfil
FROM dbo.tbPerfil p WHERE p.Nombre = N'Paciente';
GO

/* 3) M�dico enlazado al usuario (perfil Doctor) � 1:1 */
INSERT INTO dbo.tbMedico (Nombre, Identificacion, Correo, Estado, ConsecutivoUsuario)
SELECT N'Gregory House', N'MED-001', N'drhouse@cm.test', 1, u.ConsecutivoUsuario
FROM dbo.tbUsuario u
JOIN dbo.tbPerfil  p ON p.ConsecutivoPerfil = u.ConsecutivoPerfil
WHERE u.CorreoElectronico = N'drhouse@cm.test' AND p.Nombre = N'Doctor';
GO

/* 4) Especialidades (cat�logo amplio, reales) */
INSERT INTO dbo.tbEspecialidad (Nombre, Estado) VALUES
(N'Alergolog�a',1),(N'Anestesiolog�a',1),(N'Angiolog�a',1),(N'Cardiolog�a',1),(N'Cardiolog�a Pedi�trica',1),
(N'Cirug�a Cardiotor�cica',1),(N'Cirug�a General',1),(N'Cirug�a Maxilofacial',1),(N'Cirug�a Pedi�trica',1),
(N'Cirug�a Pl�stica',1),(N'Cirug�a Vascular',1),(N'Coloproctolog�a',1),(N'Dermatolog�a',1),
(N'Endocrinolog�a',1),(N'Gastroenterolog�a',1),(N'Geriatr�a',1),(N'Ginecolog�a y Obstetricia',1),
(N'Hematolog�a',1),(N'Hepatolog�a',1),(N'Infectolog�a',1),(N'Medicina del Deporte',1),
(N'Medicina de Emergencias',1),(N'Medicina Familiar',1),(N'Medicina F�sica y Rehabilitaci�n',1),
(N'Medicina Interna',1),(N'Nefrolog�a',1),(N'Neonatolog�a',1),(N'Neumolog�a',1),(N'Neurocirug�a',1),
(N'Neurolog�a',1),(N'Nutriolog�a Cl�nica',1),(N'Odontolog�a',1),(N'Oncolog�a M�dica',1),
(N'Oncolog�a Quir�rgica',1),(N'Oncolog�a Radioter�pica',1),(N'Oftalmolog�a',1),(N'Oncohematolog�a',1),
(N'Ortopedia y Traumatolog�a',1),(N'Otorrinolaringolog�a',1),(N'Pediatr�a',1),(N'Psiquiatr�a',1),
(N'Radiolog�a e Imagen',1),(N'Reumatolog�a',1),(N'Urolog�a',1),(N'Patolog�a',1),
(N'Medicina del Trabajo',1),(N'Medicina Paliativa',1),(N'Medicina Preventiva',1),
(N'Toxicolog�a',1),(N'Medicina Intensiva (UCI)',1),(N'Microbiolog�a',1),
(N'Gen�tica M�dica',1),(N'Inmunolog�a Cl�nica',1),(N'Medicina del Sue�o',1),
(N'Dolor y Cuidados Paliativos',1),(N'Foniatr�a',1),(N'Proctolog�a',1),(N'Androlog�a',1);
GO

/* 5) Relaci�n M�dico-Especialidad (Dr. House con 2 especialidades reales) */
INSERT INTO dbo.tbMedicoEspecialidad (ConsecutivoMedico, ConsecutivoEspecialidad)
SELECT m.ConsecutivoMedico, e.ConsecutivoEspecialidad
FROM dbo.tbMedico m
JOIN dbo.tbEspecialidad e ON e.Nombre = N'Medicina Interna'
WHERE m.Identificacion = N'MED-001';

INSERT INTO dbo.tbMedicoEspecialidad (ConsecutivoMedico, ConsecutivoEspecialidad)
SELECT m.ConsecutivoMedico, e.ConsecutivoEspecialidad
FROM dbo.tbMedico m
JOIN dbo.tbEspecialidad e ON e.Nombre = N'Cardiolog�a'
WHERE m.Identificacion = N'MED-001';
GO

/* 6) Horarios del m�dico (L-V, bloques simples) */
DECLARE @MedicoId INT = (SELECT ConsecutivoMedico FROM dbo.tbMedico WHERE Identificacion = N'MED-001');

INSERT INTO dbo.tbHorarioMedico (ConsecutivoMedico, DiaSemana, HoraInicio, HoraFin) VALUES
(@MedicoId, 1, '08:00', '12:00'),  -- Lunes
(@MedicoId, 2, '08:00', '12:00'),  -- Martes
(@MedicoId, 3, '08:00', '12:00'),  -- Mi�rcoles
(@MedicoId, 4, '13:00', '17:00'),  -- Jueves
(@MedicoId, 5, '13:00', '17:00');  -- Viernes
GO


-- =============================
-- 4) Stored Procedures
-- =============================

USE BDCitasMedicas;
GO

SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO

-- Limpieza de procedimientos (idempotente)
IF OBJECT_ID(N'dbo.sp_ValidarSolapeCita', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_ValidarSolapeCita;
GO
IF OBJECT_ID(N'dbo.sp_GetCitas', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_GetCitas;
GO
IF OBJECT_ID(N'dbo.sp_InsertCita', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_InsertCita;
GO
IF OBJECT_ID(N'dbo.sp_EditarCita', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_EditarCita;
GO
IF OBJECT_ID(N'dbo.sp_CancelarCita', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_CancelarCita;
GO
IF OBJECT_ID(N'dbo.sp_MarcarCitaAtendida', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_MarcarCitaAtendida;
GO
IF OBJECT_ID(N'dbo.sp_GetCitasPorDoctor', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_GetCitasPorDoctor;
GO
IF OBJECT_ID(N'dbo.sp_ListarEspecialidades', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_ListarEspecialidades;
GO
IF OBJECT_ID(N'dbo.sp_CrearEspecialidad', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_CrearEspecialidad;
GO
IF OBJECT_ID(N'dbo.sp_EditarEspecialidad', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_EditarEspecialidad;
GO
IF OBJECT_ID(N'dbo.sp_EliminarEspecialidad', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_EliminarEspecialidad;
GO
IF OBJECT_ID(N'dbo.sp_ListarEspecialidadesPorMedico', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_ListarEspecialidadesPorMedico;
GO
IF OBJECT_ID(N'dbo.sp_AgregarEspecialidadMedico', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_AgregarEspecialidadMedico;
GO
IF OBJECT_ID(N'dbo.sp_ReporteResumenGeneral', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_ReporteResumenGeneral;
GO


-- =========================================
-- sp_ValidarSolapeCita (con @CitaActualId opcional)
-- =========================================
CREATE PROCEDURE dbo.sp_ValidarSolapeCita
    @MedicoId      INT,
    @Fecha         DATE,
    @HoraInicio    TIME(0),
    @HoraFin       TIME(0),
    @CitaActualId  INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @HaySolape BIT = 0;
    DECLARE @CitaChoque INT = NULL;
    DECLARE @HayFueraHorario BIT = 0;

    -- Normalizar día de la semana a 1..7 con lunes=1
    DECLARE @DiaSemana TINYINT;
    DECLARE @prevDF INT = @@DATEFIRST;
    SET DATEFIRST 1;
    SET @DiaSemana = DATEPART(WEEKDAY, @Fecha);
    SET DATEFIRST @prevDF;

    -- 1) Validar que la cita esté dentro del horario del médico
    IF NOT EXISTS (
        SELECT 1
        FROM dbo.tbHorarioMedico h
        WHERE h.ConsecutivoMedico = @MedicoId
          AND h.DiaSemana = @DiaSemana
          AND @HoraInicio >= h.HoraInicio
          AND @HoraFin    <= h.HoraFin
    )
    BEGIN
        SET @HayFueraHorario = 1;
    END

    -- 2) Validar solape, ignorando la cita actual si se edita
    IF @HayFueraHorario = 0
    BEGIN
        SELECT TOP 1 @CitaChoque = C.ConsecutivoCita
        FROM dbo.tbCita C
        WHERE
            C.ConsecutivoMedico = @MedicoId
            AND C.Fecha = @Fecha
            AND C.Estado <> N'Cancelada'
            AND (@HoraInicio < C.HoraFin) AND (C.HoraInicio < @HoraFin)
            AND (@CitaActualId IS NULL OR C.ConsecutivoCita <> @CitaActualId);

        IF @CitaChoque IS NOT NULL
            SET @HaySolape = 1;
    END

    SELECT 
        CAST(@HayFueraHorario AS INT) AS HayFueraHorario,
        CAST(@HaySolape AS INT)       AS HaySolape,
        @CitaChoque                   AS ConsecutivoCitaChoque;
END
GO

-- =========================================
-- Citas: listar todas
-- =========================================
CREATE PROCEDURE dbo.sp_GetCitas
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        C.ConsecutivoCita         AS IdCita,
        C.ConsecutivoMedico       AS IdDoctor,
        C.ConsecutivoPaciente     AS IdPaciente,
        UMed.Nombre               AS NombreDoctor,
        UPac.Nombre               AS NombrePaciente,
        DATEADD(SECOND, DATEDIFF(SECOND, 0, C.HoraInicio), CAST(C.Fecha AS DATETIME)) AS FechaHoraInicio,
        DATEADD(SECOND, DATEDIFF(SECOND, 0, C.HoraFin),    CAST(C.Fecha AS DATETIME)) AS FechaHoraFin,
        C.Observaciones           AS Motivo,
        C.Estado
    FROM dbo.tbCita C
    INNER JOIN dbo.tbMedico  M     ON M.ConsecutivoMedico     = C.ConsecutivoMedico
    INNER JOIN dbo.tbUsuario UMed  ON UMed.ConsecutivoUsuario = M.ConsecutivoUsuario
    INNER JOIN dbo.tbUsuario UPac  ON UPac.ConsecutivoUsuario = C.ConsecutivoPaciente
    ORDER BY C.Fecha DESC, C.HoraInicio ASC;
END
GO

-- =========================================
-- Citas: insertar
-- =========================================
CREATE PROCEDURE dbo.sp_InsertCita
    @DoctorId     INT,
    @PacienteId   INT,
    @FechaInicio  DATETIME,
    @FechaFin     DATETIME,
    @Motivo       NVARCHAR(200)
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        IF @FechaFin <= @FechaInicio
        BEGIN
            SELECT 0 AS Codigo, N'La hora de fin debe ser mayor que la de inicio.' AS Mensaje;
            RETURN;
        END;

        DECLARE @Fecha DATE      = CAST(@FechaInicio AS DATE);
        DECLARE @HoraInicio TIME(0) = CAST(@FechaInicio AS TIME(0));
        DECLARE @HoraFin    TIME(0) = CAST(@FechaFin   AS TIME(0));

        DECLARE @HayFueraHorario INT, @HaySolape INT, @CitaChoque INT;

        -- Validación de horario + solape
        DECLARE @tmp TABLE (HayFueraHorario INT, HaySolape INT, ConsecutivoCitaChoque INT);
        INSERT INTO @tmp
        EXEC dbo.sp_ValidarSolapeCita
            @MedicoId = @DoctorId,
            @Fecha = @Fecha,
            @HoraInicio = @HoraInicio,
            @HoraFin = @HoraFin,
            @CitaActualId = NULL;

        SELECT TOP 1
            @HayFueraHorario = HayFueraHorario,
            @HaySolape = HaySolape,
            @CitaChoque = ConsecutivoCitaChoque
        FROM @tmp;

        IF @HayFueraHorario = 1
        BEGIN
            SELECT 0 AS Codigo, N'La cita está fuera del horario laboral del médico.' AS Mensaje;
            RETURN;
        END;

        IF @HaySolape = 1
        BEGIN
            SELECT 0 AS Codigo, N'La cita se solapa con otra cita del médico.' AS Mensaje,
                   @CitaChoque AS ConsecutivoCitaChoque;
            RETURN;
        END;

        INSERT INTO dbo.tbCita (
            ConsecutivoMedico,
            ConsecutivoPaciente,
            Fecha,
            HoraInicio,
            HoraFin,
            Observaciones,
            Estado
        )
        VALUES (
            @DoctorId,
            @PacienteId,
            @Fecha,
            @HoraInicio,
            @HoraFin,
            @Motivo,
            N'Programada'
        );

        SELECT 1 AS Codigo, N'Cita registrada correctamente.' AS Mensaje;
    END TRY
    BEGIN CATCH
        SELECT 0 AS Codigo, N'Error al registrar la cita: ' + ERROR_MESSAGE() AS Mensaje;
    END CATCH
END
GO

-- =========================================
-- Citas: editar / reprogramar
-- =========================================
CREATE PROCEDURE dbo.sp_EditarCita
    @IdCita       INT,
    @DoctorId     INT,
    @PacienteId   INT,
    @Fecha        DATE,
    @HoraInicio   TIME(0),
    @HoraFin      TIME(0),
    @Motivo       NVARCHAR(200)
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        IF @HoraFin <= @HoraInicio
        BEGIN
            SELECT 0 AS Codigo, N'La hora de fin debe ser mayor que la de inicio.' AS Mensaje;
            RETURN;
        END;

        IF NOT EXISTS (SELECT 1 FROM dbo.tbCita WHERE ConsecutivoCita = @IdCita)
        BEGIN
            SELECT 0 AS Codigo, N'La cita especificada no existe.' AS Mensaje;
            RETURN;
        END;

        DECLARE @HayFueraHorario INT, @HaySolape INT, @CitaChoque INT;

        DECLARE @tmp TABLE (HayFueraHorario INT, HaySolape INT, ConsecutivoCitaChoque INT);
        INSERT INTO @tmp
        EXEC dbo.sp_ValidarSolapeCita
            @MedicoId = @DoctorId,
            @Fecha = @Fecha,
            @HoraInicio = @HoraInicio,
            @HoraFin = @HoraFin,
            @CitaActualId = @IdCita;

        SELECT TOP 1
            @HayFueraHorario = HayFueraHorario,
            @HaySolape = HaySolape,
            @CitaChoque = ConsecutivoCitaChoque
        FROM @tmp;

        IF @HayFueraHorario = 1
        BEGIN
            SELECT 0 AS Codigo, N'La cita está fuera del horario laboral del médico.' AS Mensaje;
            RETURN;
        END;

        IF @HaySolape = 1
        BEGIN
            SELECT 0 AS Codigo, N'La cita se solapa con otra cita del médico.' AS Mensaje,
                   @CitaChoque AS ConsecutivoCitaChoque;
            RETURN;
        END;

        UPDATE dbo.tbCita
        SET
            ConsecutivoMedico   = @DoctorId,
            ConsecutivoPaciente = @PacienteId,
            Fecha               = @Fecha,
            HoraInicio          = @HoraInicio,
            HoraFin             = @HoraFin,
            Observaciones       = @Motivo,
            Estado              = N'Reprogramada'
        WHERE ConsecutivoCita = @IdCita;

        SELECT 1 AS Codigo, N'Cita actualizada correctamente.' AS Mensaje;
    END TRY
    BEGIN CATCH
        SELECT 0 AS Codigo, N'Error al actualizar la cita: ' + ERROR_MESSAGE() AS Mensaje;
    END CATCH
END
GO

-- =========================================
-- Citas: cancelar
-- =========================================
CREATE PROCEDURE dbo.sp_CancelarCita
    @IdCita INT,
    @Motivo NVARCHAR(500)
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        UPDATE dbo.tbCita
        SET Estado = N'Cancelada',
            Observaciones = ISNULL(@Motivo, N'Cancelada por el usuario.')
        WHERE ConsecutivoCita = @IdCita;

        SELECT 1 AS Codigo, N'Cita cancelada correctamente.' AS Mensaje;
    END TRY
    BEGIN CATCH
        SELECT 0 AS Codigo, N'Error al cancelar la cita: ' + ERROR_MESSAGE() AS Mensaje;
    END CATCH
END
GO

-- =========================================
-- Citas: marcar como atendida (Estado='Completada')
-- =========================================
CREATE PROCEDURE dbo.sp_MarcarCitaAtendida
    @IdCita INT
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        IF NOT EXISTS (SELECT 1 FROM dbo.tbCita WHERE ConsecutivoCita = @IdCita)
        BEGIN
            SELECT 0 AS Codigo, N'La cita especificada no existe.' AS Mensaje;
            RETURN;
        END;

        IF EXISTS (SELECT 1 FROM dbo.tbCita WHERE ConsecutivoCita = @IdCita AND Estado = N'Cancelada')
        BEGIN
            SELECT 0 AS Codigo, N'No se puede marcar como atendida una cita cancelada.' AS Mensaje;
            RETURN;
        END;

        UPDATE dbo.tbCita
        SET Estado = N'Completada'
        WHERE ConsecutivoCita = @IdCita;

        SELECT 1 AS Codigo, N'Cita marcada como completada correctamente.' AS Mensaje;
    END TRY
    BEGIN CATCH
        SELECT 0 AS Codigo, N'Error al actualizar cita: ' + ERROR_MESSAGE() AS Mensaje;
    END CATCH
END
GO

-- =========================================
-- Citas: listar por doctor (por id de usuario del médico)
-- =========================================
CREATE PROCEDURE dbo.sp_GetCitasPorDoctor
    @IdUsuario INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        C.ConsecutivoCita AS IdCita,
        UPac.Nombre       AS NombrePaciente,
        UMed.Nombre       AS NombreDoctor,
        DATEADD(SECOND, DATEDIFF(SECOND, 0, C.HoraInicio), CAST(C.Fecha AS DATETIME)) AS FechaHoraInicio,
        DATEADD(SECOND, DATEDIFF(SECOND, 0, C.HoraFin),    CAST(C.Fecha AS DATETIME)) AS FechaHoraFin,
        C.Observaciones   AS Motivo,
        C.Estado,
        C.ConsecutivoMedico   AS IdDoctor,
        C.ConsecutivoPaciente AS IdPaciente
    FROM dbo.tbCita C
    INNER JOIN dbo.tbMedico  M    ON M.ConsecutivoMedico     = C.ConsecutivoMedico
    INNER JOIN dbo.tbUsuario UMed ON UMed.ConsecutivoUsuario = M.ConsecutivoUsuario
    INNER JOIN dbo.tbUsuario UPac ON UPac.ConsecutivoUsuario = C.ConsecutivoPaciente
    WHERE M.ConsecutivoUsuario = @IdUsuario
      AND C.Estado <> N'Cancelada'
    ORDER BY C.Fecha DESC, C.HoraInicio ASC;
END
GO

-- =========================================
-- Especialidades: listar
-- =========================================
CREATE OR ALTER PROCEDURE dbo.sp_ListarEspecialidades
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        ConsecutivoEspecialidad,
        Nombre,
        Estado
    FROM dbo.tbEspecialidad;
END
GO

-- =========================================
-- Especialidades: crear
-- =========================================
CREATE OR ALTER PROCEDURE dbo.sp_CrearEspecialidad
    @Nombre NVARCHAR(120)
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.tbEspecialidad (Nombre, Estado)
    VALUES (@Nombre, 1);
END
GO

-- =========================================
-- Especialidades: editar
-- =========================================
CREATE OR ALTER PROCEDURE dbo.sp_EditarEspecialidad
    @ConsecutivoEspecialidad INT,
    @Nombre NVARCHAR(120),
    @Estado BIT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE dbo.tbEspecialidad
    SET Nombre = @Nombre,
        Estado = @Estado
    WHERE ConsecutivoEspecialidad = @ConsecutivoEspecialidad;
END
GO

-- =========================================
-- Especialidades: eliminar (soft delete)
-- =========================================
CREATE OR ALTER PROCEDURE dbo.sp_EliminarEspecialidad
    @ConsecutivoEspecialidad INT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE dbo.tbEspecialidad
    SET Estado = 0
    WHERE ConsecutivoEspecialidad = @ConsecutivoEspecialidad;
END
GO

-- =========================================
-- Especialidades por médico
-- =========================================
CREATE OR ALTER PROCEDURE dbo.sp_ListarEspecialidadesPorMedico
    @ConsecutivoMedico INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT 
        me.ConsecutivoMedico,
        me.ConsecutivoEspecialidad,
        e.Nombre AS NombreEspecialidad
    FROM dbo.tbMedicoEspecialidad me
    JOIN dbo.tbEspecialidad e 
      ON e.ConsecutivoEspecialidad = me.ConsecutivoEspecialidad
    WHERE me.ConsecutivoMedico = @ConsecutivoMedico;
END
GO

-- =========================================
-- Agregar especialidad a médico (si no existe)
-- =========================================
CREATE OR ALTER PROCEDURE dbo.sp_AgregarEspecialidadMedico
    @ConsecutivoMedico INT,
    @ConsecutivoEspecialidad INT
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.tbMedicoEspecialidad
        WHERE ConsecutivoMedico = @ConsecutivoMedico
          AND ConsecutivoEspecialidad = @ConsecutivoEspecialidad
    )
    BEGIN
        INSERT INTO dbo.tbMedicoEspecialidad (
            ConsecutivoMedico,
            ConsecutivoEspecialidad
        )
        VALUES (
            @ConsecutivoMedico,
            @ConsecutivoEspecialidad
        );
    END
END
GO

-- =========================================
-- Reporte: resumen general
-- =========================================
CREATE OR ALTER PROCEDURE dbo.sp_ReporteResumenGeneral
(
    @FechaInicio DATE,
    @FechaFin    DATE
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        COUNT(c.ConsecutivoCita) AS TotalCitas,
        COALESCE(SUM(CASE WHEN c.Estado = N'Programada' THEN 1 ELSE 0 END), 0) AS CitasProgramadas,
        COALESCE(SUM(CASE WHEN c.Estado = N'Completada' THEN 1 ELSE 0 END), 0) AS CitasCompletadas,
        COALESCE(SUM(CASE WHEN c.Estado = N'Cancelada'  THEN 1 ELSE 0 END), 0) AS CitasCanceladas,
        COALESCE((SELECT COUNT(*) FROM dbo.tbMedico WHERE Estado = 1), 0) AS TotalMedicos,
        COALESCE((
            SELECT COUNT(*)
            FROM dbo.tbUsuario u
            INNER JOIN dbo.tbPerfil p ON p.ConsecutivoPerfil = u.ConsecutivoPerfil
            WHERE p.Nombre = N'Paciente' AND u.Estado = 1
        ), 0) AS TotalPacientes
    FROM dbo.tbCita c
    WHERE c.Fecha BETWEEN @FechaInicio AND @FechaFin;
END
GO


-- =============================
-- 5) Stored Procedures (Administración: usuarios, médicos, horarios, etc.)
--     (Incluye los SPs del archivo sps.sql + compat con el proyecto)
-- =============================

USE BDCitasMedicas;
GO

SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO


IF OBJECT_ID(N'dbo.sp_GetMedicos', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_GetMedicos;
GO
IF OBJECT_ID(N'dbo.sp_GetMedicoPorId', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_GetMedicoPorId;
GO
IF OBJECT_ID(N'dbo.sp_InsertMedico', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_InsertMedico;
GO
IF OBJECT_ID(N'dbo.sp_UpdateMedico', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_UpdateMedico;
GO
IF OBJECT_ID(N'dbo.sp_DeleteMedico', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_DeleteMedico;
GO

IF OBJECT_ID(N'dbo.sp_GetHorariosPorMedico', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_GetHorariosPorMedico;
GO
IF OBJECT_ID(N'dbo.sp_InsertHorarioMedico', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_InsertHorarioMedico;
GO

IF OBJECT_ID(N'dbo.sp_GetEspecialidadesPorMedico', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_GetEspecialidadesPorMedico;
GO
IF OBJECT_ID(N'dbo.sp_InsertMedicoEspecialidad', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_InsertMedicoEspecialidad;
GO

IF OBJECT_ID(N'dbo.sp_GetUsuariosPorPerfil', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_GetUsuariosPorPerfil;
GO
IF OBJECT_ID(N'dbo.sp_GetUsuarioPorId', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_GetUsuarioPorId;
GO
IF OBJECT_ID(N'dbo.sp_UpdateUsuario', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_UpdateUsuario;
GO
IF OBJECT_ID(N'dbo.sp_DeleteUsuario', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_DeleteUsuario;
GO
IF OBJECT_ID(N'dbo.sp_CambiarContrasena', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_CambiarContrasena;
GO

IF OBJECT_ID(N'dbo.sp_InsertUsuario', N'P') IS NOT NULL DROP PROCEDURE dbo.sp_InsertUsuario;
GO
CREATE PROCEDURE dbo.sp_GetMedicos
AS
BEGIN
    SET NOCOUNT ON;

    SELECT  m.ConsecutivoMedico,
            m.Nombre,
            m.Identificacion,
            m.Correo AS CorreoElectronico,
            m.Estado,
            m.ConsecutivoUsuario
    FROM    dbo.tbMedico m;
END;
GO


CREATE PROCEDURE dbo.sp_GetMedicoPorId
(
    @ConsecutivoMedico INT
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT  m.ConsecutivoMedico,
            m.Nombre,
            m.Identificacion,
            m.Correo AS CorreoElectronico,
            m.Estado,
            m.ConsecutivoUsuario
    FROM    dbo.tbMedico m
    WHERE   m.ConsecutivoMedico = @ConsecutivoMedico;
END;
GO


CREATE PROCEDURE dbo.sp_InsertMedico
(
    @ConsecutivoUsuario INT,
    @Nombre             NVARCHAR(120),
    @Identificacion     NVARCHAR(25),
    @Correo             NVARCHAR(150),
    @Estado             BIT
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Codigo        INT;
    DECLARE @Mensaje       NVARCHAR(200);
    DECLARE @NuevoMedicoId INT;

    IF NOT EXISTS (SELECT 1 FROM dbo.tbUsuario WHERE ConsecutivoUsuario = @ConsecutivoUsuario)
    BEGIN
        SET @Codigo  = 0;
        SET @Mensaje = N'No existe el usuario asociado.';
    END
    ELSE
    BEGIN
        INSERT INTO dbo.tbMedico
            (Nombre, Identificacion, Correo, Estado, ConsecutivoUsuario)
        VALUES
            (@Nombre, @Identificacion, @Correo, @Estado, @ConsecutivoUsuario);

        SET @NuevoMedicoId = SCOPE_IDENTITY();
        SET @Codigo        = 1;
        SET @Mensaje       = N'Médico creado correctamente.';
    END

    SELECT @Codigo        AS Codigo,
           @Mensaje       AS Mensaje,
           @NuevoMedicoId AS ConsecutivoMedico;
END;
GO


CREATE PROCEDURE dbo.sp_UpdateMedico
    @ConsecutivoMedico INT,
    @Nombre NVARCHAR(120),
    @Identificacion NVARCHAR(25),
    @Correo NVARCHAR(150),
    @Estado BIT
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        BEGIN TRAN;

        IF NOT EXISTS (SELECT 1 FROM dbo.tbMedico WHERE ConsecutivoMedico = @ConsecutivoMedico)
        BEGIN
            ROLLBACK;
            SELECT 0 AS Codigo, N'No se encontró el médico.' AS Mensaje;
            RETURN;
        END

        DECLARE @ConsecutivoUsuario INT =
            (SELECT ConsecutivoUsuario FROM dbo.tbMedico WHERE ConsecutivoMedico = @ConsecutivoMedico);

        UPDATE dbo.tbMedico
        SET Nombre = @Nombre,
            Identificacion = @Identificacion,
            Correo = @Correo,
            Estado = @Estado
        WHERE ConsecutivoMedico = @ConsecutivoMedico;

        -- Mantener sincronizado el usuario asociado (si existe)
        IF @ConsecutivoUsuario IS NOT NULL
        BEGIN
            UPDATE dbo.tbUsuario
            SET Nombre = @Nombre,
                Identificacion = @Identificacion,
                CorreoElectronico = @Correo,
                Estado = @Estado
            WHERE ConsecutivoUsuario = @ConsecutivoUsuario;
        END

        COMMIT;

        SELECT 1 AS Codigo, N'Médico actualizado correctamente.' AS Mensaje;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        SELECT 0 AS Codigo, ERROR_MESSAGE() AS Mensaje;
    END CATCH
END
GO


CREATE PROCEDURE dbo.sp_DeleteMedico
    @ConsecutivoMedico INT
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        BEGIN TRAN;

        IF NOT EXISTS (SELECT 1 FROM dbo.tbMedico WHERE ConsecutivoMedico = @ConsecutivoMedico)
        BEGIN
            ROLLBACK;
            SELECT 0 AS Codigo, N'No se encontró el médico.' AS Mensaje;
            RETURN;
        END

        DECLARE @ConsecutivoUsuario INT =
            (SELECT ConsecutivoUsuario FROM dbo.tbMedico WHERE ConsecutivoMedico = @ConsecutivoMedico);

        UPDATE dbo.tbMedico
        SET Estado = 0
        WHERE ConsecutivoMedico = @ConsecutivoMedico;

        -- Desactivar usuario asociado también
        IF @ConsecutivoUsuario IS NOT NULL
        BEGIN
            UPDATE dbo.tbUsuario
            SET Estado = 0
            WHERE ConsecutivoUsuario = @ConsecutivoUsuario;
        END

        COMMIT;

        SELECT 1 AS Codigo, N'Médico desactivado correctamente.' AS Mensaje;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        SELECT 0 AS Codigo, ERROR_MESSAGE() AS Mensaje;
    END CATCH
END
GO


CREATE PROCEDURE dbo.sp_GetHorariosPorMedico
(
    @ConsecutivoMedico INT
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT ConsecutivoHorario,
           ConsecutivoMedico,
           DiaSemana,
           HoraInicio,
           HoraFin
    FROM   dbo.tbHorarioMedico
    WHERE  ConsecutivoMedico = @ConsecutivoMedico;
END;
GO


CREATE PROCEDURE dbo.sp_InsertHorarioMedico
(
    @ConsecutivoMedico INT,
    @DiaSemana         TINYINT,   -- 1=lunes ... 7=domingo (por ejemplo)
    @HoraInicio        TIME(0),
    @HoraFin           TIME(0)
)
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.tbHorarioMedico (ConsecutivoMedico, DiaSemana, HoraInicio, HoraFin)
    VALUES (@ConsecutivoMedico, @DiaSemana, @HoraInicio, @HoraFin);
END;
GO


CREATE PROCEDURE dbo.sp_GetEspecialidadesPorMedico
(
    @ConsecutivoMedico INT
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT me.ConsecutivoMedico,
           me.ConsecutivoEspecialidad
           -- aquí puedes hacer JOIN a tbEspecialidad para sacar el nombre
    FROM   dbo.tbMedicoEspecialidad me
    WHERE  me.ConsecutivoMedico = @ConsecutivoMedico;
END;
GO


CREATE PROCEDURE dbo.sp_InsertMedicoEspecialidad
(
    @ConsecutivoMedico     INT,
    @ConsecutivoEspecialidad INT
)
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (
        SELECT 1
        FROM   dbo.tbMedicoEspecialidad
        WHERE  ConsecutivoMedico     = @ConsecutivoMedico
          AND  ConsecutivoEspecialidad = @ConsecutivoEspecialidad
    )
    BEGIN
        INSERT INTO dbo.tbMedicoEspecialidad (ConsecutivoMedico, ConsecutivoEspecialidad)
        VALUES (@ConsecutivoMedico, @ConsecutivoEspecialidad);
    END
END;
GO


CREATE PROCEDURE dbo.sp_GetUsuariosPorPerfil
(
    @ConsecutivoPerfil INT
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT  ConsecutivoUsuario,
            Identificacion,
            Nombre,
            CorreoElectronico,
            Estado,
            ConsecutivoPerfil
    FROM    dbo.tbUsuario
    WHERE   ConsecutivoPerfil = @ConsecutivoPerfil;
END;
GO


CREATE PROCEDURE dbo.sp_GetUsuarioPorId
    @ConsecutivoUsuario INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        u.ConsecutivoUsuario,
        u.Identificacion,
        u.Nombre,
        u.CorreoElectronico,
        u.Contrasenna,
        u.Estado,
        u.ConsecutivoPerfil,
        p.Nombre AS NombrePerfil
    FROM dbo.tbUsuario u
    INNER JOIN dbo.tbPerfil p ON p.ConsecutivoPerfil = u.ConsecutivoPerfil
    WHERE u.ConsecutivoUsuario = @ConsecutivoUsuario;
END
GO


CREATE PROCEDURE dbo.sp_UpdateUsuario
(
    @ConsecutivoUsuario INT,
    @Identificacion     NVARCHAR(25),
    @Nombre             NVARCHAR(120),
    @Correo             NVARCHAR(150),
    @Estado             BIT,
    @ConsecutivoPerfil  INT
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Codigo  INT;
    DECLARE @Mensaje NVARCHAR(200);

    IF NOT EXISTS (SELECT 1 FROM dbo.tbUsuario WHERE ConsecutivoUsuario = @ConsecutivoUsuario)
    BEGIN
        SET @Codigo  = 0;
        SET @Mensaje = N'No se encontró el usuario.';
    END
    ELSE
    BEGIN
        UPDATE dbo.tbUsuario
        SET Identificacion    = @Identificacion,
            Nombre            = @Nombre,
            CorreoElectronico = @Correo,
            Estado            = @Estado,
            ConsecutivoPerfil = @ConsecutivoPerfil
        WHERE ConsecutivoUsuario = @ConsecutivoUsuario;

        SET @Codigo  = 1;
        SET @Mensaje = N'Usuario actualizado correctamente.';
    END

    SELECT @Codigo AS Codigo, @Mensaje AS Mensaje;
END;
GO


CREATE PROCEDURE dbo.sp_DeleteUsuario
(
    @ConsecutivoUsuario INT
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Codigo  INT;
    DECLARE @Mensaje NVARCHAR(200);

    IF NOT EXISTS (SELECT 1 FROM dbo.tbUsuario WHERE ConsecutivoUsuario = @ConsecutivoUsuario)
    BEGIN
        SET @Codigo  = 0;
        SET @Mensaje = N'No se encontró el usuario.';
    END
    ELSE
    BEGIN
        UPDATE dbo.tbUsuario
        SET Estado = 0
        WHERE ConsecutivoUsuario = @ConsecutivoUsuario;

        SET @Codigo  = 1;
        SET @Mensaje = N'Usuario desactivado correctamente.';
    END

    SELECT @Codigo AS Codigo, @Mensaje AS Mensaje;
END;
GO


CREATE PROCEDURE dbo.sp_CambiarContrasena
(
    @ConsecutivoUsuario INT,
    @ContrasenaActual   NVARCHAR(100),
    @ContrasenaNueva    NVARCHAR(100)
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Codigo  INT;
    DECLARE @Mensaje NVARCHAR(200);

    -- Validar contraseña actual
    IF NOT EXISTS (
        SELECT 1
        FROM   dbo.tbUsuario
        WHERE  ConsecutivoUsuario = @ConsecutivoUsuario
          AND  Contrasenna = @ContrasenaActual
          AND  Estado = 1
    )
    BEGIN
        SET @Codigo  = 0;
        SET @Mensaje = N'La contraseña actual es incorrecta.';
    END
    ELSE
    BEGIN
        UPDATE dbo.tbUsuario
        SET    Contrasenna = @ContrasenaNueva
        WHERE  ConsecutivoUsuario = @ConsecutivoUsuario;

        SET @Codigo  = 1;
        SET @Mensaje = N'Contraseña actualizada correctamente.';
    END

    SELECT @Codigo  AS Codigo,
           @Mensaje AS Mensaje;
END;
GO


CREATE OR ALTER PROCEDURE dbo.sp_InsertUsuario
    @Identificacion     NVARCHAR(25),
    @Nombre             NVARCHAR(120),
    @CorreoElectronico  NVARCHAR(150),
    @Contrasenna        NVARCHAR(100),
    @Estado             BIT,
    @ConsecutivoPerfil  INT
AS
BEGIN
    SET NOCOUNT ON;

    -- Validaciones de duplicados (evita que explote por UNIQUE)
    IF EXISTS (SELECT 1 FROM dbo.tbUsuario WHERE CorreoElectronico = @CorreoElectronico)
    BEGIN
        SELECT 0 AS Codigo, N'El correo ya está registrado.' AS Mensaje, 0 AS ConsecutivoUsuario;
        RETURN;
    END

    IF EXISTS (SELECT 1 FROM dbo.tbUsuario WHERE Identificacion = @Identificacion)
    BEGIN
        SELECT 0 AS Codigo, N'La identificación ya está registrada.' AS Mensaje, 0 AS ConsecutivoUsuario;
        RETURN;
    END

    BEGIN TRY
        INSERT INTO dbo.tbUsuario
            (Identificacion, Nombre, CorreoElectronico, Contrasenna, Estado, ConsecutivoPerfil)
        VALUES
            (@Identificacion, @Nombre, @CorreoElectronico, @Contrasenna, @Estado, @ConsecutivoPerfil);

        DECLARE @ConsecutivoUsuario INT = SCOPE_IDENTITY();

        SELECT 1 AS Codigo, N'Usuario creado correctamente.' AS Mensaje, @ConsecutivoUsuario AS ConsecutivoUsuario;
    END TRY
    BEGIN CATCH
        SELECT 0 AS Codigo, ERROR_MESSAGE() AS Mensaje, 0 AS ConsecutivoUsuario;
    END CATCH
END
GO

ALTER TABLE dbo.tbUsuario
ADD EmailConfirmado BIT NOT NULL CONSTRAINT DF_tbUsuario_EmailConfirmado DEFAULT(0),
    EmailTokenHash VARBINARY(32) NULL,
    EmailTokenExpira DATETIME2(0) NULL;
GO

CREATE OR ALTER PROCEDURE dbo.sp_SetEmailToken
    @ConsecutivoUsuario INT,
    @TokenHash VARBINARY(32),
    @Expira DATETIME2(0)
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.tbUsuario
    SET EmailTokenHash = @TokenHash,
        EmailTokenExpira = @Expira,
        EmailConfirmado = 0
    WHERE ConsecutivoUsuario = @ConsecutivoUsuario;
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_ConfirmarEmail
    @ConsecutivoUsuario INT,
    @TokenHash VARBINARY(32)
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM dbo.tbUsuario
        WHERE ConsecutivoUsuario = @ConsecutivoUsuario
          AND EmailConfirmado = 0
          AND EmailTokenHash = @TokenHash
          AND EmailTokenExpira >= SYSUTCDATETIME()
    )
    BEGIN
        UPDATE dbo.tbUsuario
        SET EmailConfirmado = 1,
            EmailTokenHash = NULL,
            EmailTokenExpira = NULL
        WHERE ConsecutivoUsuario = @ConsecutivoUsuario;

        SELECT 1 AS Codigo, N'Correo confirmado.' AS Mensaje;
        RETURN;
    END

    SELECT 0 AS Codigo, N'Token inválido o expirado.' AS Mensaje;
END
GO


/* 1) Flag de confirmación de correo */
IF COL_LENGTH('dbo.tbUsuario', 'EmailConfirmado') IS NULL
BEGIN
    ALTER TABLE dbo.tbUsuario
    ADD EmailConfirmado BIT NOT NULL
        CONSTRAINT DF_tbUsuario_EmailConfirmado DEFAULT(0);
END
GO

/* Si quieres que tus usuarios semilla puedan loguear sin confirmar */
UPDATE dbo.tbUsuario
SET EmailConfirmado = 1
WHERE CorreoElectronico IN (N'admin@cm.test', N'drhouse@cm.test', N'paciente@cm.test');
GO

/* 2) Tabla para tokens de confirmación */
IF OBJECT_ID('dbo.tbEmailConfirmacion','U') IS NOT NULL
    DROP TABLE dbo.tbEmailConfirmacion;
GO

CREATE TABLE dbo.tbEmailConfirmacion(
    Id INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbEmailConfirmacion PRIMARY KEY,
    ConsecutivoUsuario INT NOT NULL
        CONSTRAINT FK_tbEmailConfirmacion_Usuario REFERENCES dbo.tbUsuario(ConsecutivoUsuario),
    TokenHash VARBINARY(32) NOT NULL,      -- SHA-256
    Expira DATETIME2(0) NOT NULL,
    Usado BIT NOT NULL CONSTRAINT DF_tbEmailConfirmacion_Usado DEFAULT(0),
    FechaCreacion DATETIME2(0) NOT NULL CONSTRAINT DF_tbEmailConfirmacion_Fecha DEFAULT(SYSUTCDATETIME())
);
GO

CREATE INDEX IX_tbEmailConfirmacion_User ON dbo.tbEmailConfirmacion(ConsecutivoUsuario, Usado, Expira);
GO

/* 3) Guardar/rotar token */
CREATE OR ALTER PROCEDURE dbo.sp_EmailConfirmacion_Crear
    @ConsecutivoUsuario INT,
    @TokenHash VARBINARY(32),
    @Expira DATETIME2(0)
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        -- invalidar tokens previos
        UPDATE dbo.tbEmailConfirmacion
        SET Usado = 1
        WHERE ConsecutivoUsuario = @ConsecutivoUsuario AND Usado = 0;

        INSERT INTO dbo.tbEmailConfirmacion(ConsecutivoUsuario, TokenHash, Expira)
        VALUES(@ConsecutivoUsuario, @TokenHash, @Expira);

        SELECT 1 AS Codigo, N'Token creado.' AS Mensaje;
    END TRY
    BEGIN CATCH
        SELECT 0 AS Codigo, ERROR_MESSAGE() AS Mensaje;
    END CATCH
END
GO

/* 4) Confirmar email por token */
CREATE OR ALTER PROCEDURE dbo.sp_EmailConfirmacion_Confirmar
    @TokenHash VARBINARY(32)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @UserId INT;

    SELECT TOP 1 @UserId = ConsecutivoUsuario
    FROM dbo.tbEmailConfirmacion
    WHERE TokenHash = @TokenHash
      AND Usado = 0
      AND Expira >= SYSUTCDATETIME();

    IF @UserId IS NULL
    BEGIN
        SELECT 0 AS Codigo, N'Token inválido o expirado.' AS Mensaje;
        RETURN;
    END

    BEGIN TRY
        BEGIN TRAN;

        UPDATE dbo.tbUsuario
        SET EmailConfirmado = 1
        WHERE ConsecutivoUsuario = @UserId;

        UPDATE dbo.tbEmailConfirmacion
        SET Usado = 1
        WHERE TokenHash = @TokenHash;

        COMMIT;
        SELECT 1 AS Codigo, N'Correo confirmado.' AS Mensaje;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        SELECT 0 AS Codigo, ERROR_MESSAGE() AS Mensaje;
    END CATCH
END
GO
