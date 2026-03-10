using ProyectoFinal.EF;
using ProyectoFinal.Models;
using System;
using System.Collections.Generic;
using System.Data.SqlClient;
using System.Linq;

namespace ProyectoFinal.Services
{
    public class CitaService
    {
        private readonly BDCitasMedicasEntities _context = new BDCitasMedicasEntities();

        public List<CitaDto> ListarCitas()
        {
            var result = _context.Database.SqlQuery<CitaDto>("EXEC sp_GetCitas").ToList();
            return result;
        }

        public ResultadoSP CrearCita(int doctorId, int pacienteId, DateTime fechaInicio, DateTime fechaFin, string motivo)
        {
            using (var db = new BDCitasMedicasEntities())
            {
                var result = db.Database.SqlQuery<ResultadoSP>(
                    "EXEC dbo.sp_InsertCita @DoctorId, @PacienteId, @FechaInicio, @FechaFin, @Motivo",
                    new SqlParameter("@DoctorId", doctorId),
                    new SqlParameter("@PacienteId", pacienteId),
                    new SqlParameter("@FechaInicio", fechaInicio),
                    new SqlParameter("@FechaFin", fechaFin),
                    new SqlParameter("@Motivo", motivo)
                ).FirstOrDefault();

                return result ?? new ResultadoSP { Codigo = 0, Mensaje = "No se obtuvo respuesta del procedimiento." };
            }
        }

        public ResultadoSP EditarCita(int idCita, int doctorId, int pacienteId, DateTime fechaInicio, DateTime fechaFin, string motivo)
        {
            var fecha = fechaInicio.Date;
            var horaInicio = fechaInicio.TimeOfDay;
            var horaFin = fechaFin.TimeOfDay;

            var res = _context.Database.SqlQuery<ResultadoSP>(
                "EXEC dbo.sp_EditarCita @IdCita, @DoctorId, @PacienteId, @Fecha, @HoraInicio, @HoraFin, @Motivo",
                new SqlParameter("@IdCita", idCita),
                new SqlParameter("@DoctorId", doctorId),
                new SqlParameter("@PacienteId", pacienteId),
                new SqlParameter("@Fecha", fecha),
                new SqlParameter("@HoraInicio", horaInicio),
                new SqlParameter("@HoraFin", horaFin),
                new SqlParameter("@Motivo", motivo)
            ).FirstOrDefault();

            return res ?? new ResultadoSP { Codigo = 0, Mensaje = "Respuesta nula del SP" };
        }

        public ResultadoSP CancelarCita(int idCita, string motivo)
        {
            using (var db = new BDCitasMedicasEntities())
            {
                var result = db.Database.SqlQuery<ResultadoSP>(
                    "EXEC dbo.sp_CancelarCita @IdCita, @Motivo",
                    new SqlParameter("@IdCita", idCita),
                    new SqlParameter("@Motivo", motivo ?? (object)DBNull.Value)
                ).FirstOrDefault();

                return result ?? new ResultadoSP { Codigo = 0, Mensaje = "No se obtuvo respuesta del procedimiento." };
            }
        }

        public ResultadoSP MarcarAtendida(int idCita)
        {
            using (var db = new BDCitasMedicasEntities())
            {
                try
                {
                    var res = db.Database.SqlQuery<ResultadoSP>(
                        "EXEC dbo.sp_MarcarCitaAtendida @IdCita",
                        new SqlParameter("@IdCita", idCita)
                    ).FirstOrDefault();

                    return res ?? new ResultadoSP { Codigo = 0, Mensaje = "No se obtuvo respuesta del procedimiento." };
                }
                catch (Exception ex)
                {
                    return new ResultadoSP
                    {
                        Codigo = 0,
                        Mensaje = $"Error en CitaService.MarcarAtendida: {ex.Message}"
                    };
                }
            }
        }

        public List<CitaDto> ListarCitasDoctor(int idDoctor)
        {
            using (var db = new BDCitasMedicasEntities())
            {
                try
                {
                    var result = db.Database.SqlQuery<CitaDto>(
                        "EXEC dbo.sp_GetCitasPorDoctor @IdUsuario",
                        new SqlParameter("@IdUsuario", idDoctor)
                    ).ToList();

                    return result;
                }
                catch (Exception ex)
                {
                    throw new Exception("Error al obtener las citas del doctor: " + ex.Message);
                }
            }
        }
        public List<MedicoDto> ListarMedicos()
        {
            return _context.Database
                .SqlQuery<MedicoDto>("EXEC dbo.sp_GetMedicos")
                .ToList();
        }
    }
}
