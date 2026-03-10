using ProyectoFinal.EF;
using System;
using System.Linq;
using System.Web;
using System.Web.Mvc;
using ProyectoFinal.Filters;

namespace ProyectoFinal.Controllers
{
    public class CitasPacienteController : Controller
    {
        // GET: CitasPaciente
        [NoCache]
        public ActionResult Index()
        {
            var pacienteId = Session["ConsecutivoUsuario"] as int?;
            if (pacienteId == null)
            {
                return RedirectToAction("Index", "Home");
            }

            using (var db = new BDCitasMedicasEntities())
            {
                var citas = (from c in db.tbCita
                             where c.ConsecutivoPaciente == pacienteId.Value
                             orderby c.Fecha descending, c.HoraInicio descending
                             select c).ToList();

                return View(citas);
            }
        }

        // GET: CitasPaciente/Crear
        public ActionResult Crear()
        {
            var pacienteId = Session["ConsecutivoUsuario"] as int?;
            if (pacienteId == null)
            {
                return RedirectToAction("Index", "Home");
            }

            using (var db = new BDCitasMedicasEntities())
            {
                ViewBag.Medicos = (from m in db.tbMedico
                                   where m.Estado == true
                                   select new
                                   {
                                       m.ConsecutivoMedico,
                                       Nombre = m.Nombre
                                   }).ToList()
                                  .Select(m => new SelectListItem
                                  {
                                      Value = m.ConsecutivoMedico.ToString(),
                                      Text = m.Nombre
                                  }).ToList();

                return View();
            }
        }

        // POST: CitasPaciente/Crear
        [HttpPost]
        [ValidateAntiForgeryToken]
        public ActionResult Crear(int consecutivoMedico, DateTime fecha, TimeSpan horaInicio, TimeSpan horaFin, string observaciones)
        {
            var pacienteId = Session["ConsecutivoUsuario"] as int?;
            if (pacienteId == null)
                return RedirectToAction("Index", "Home");

            try
            {
                using (var db = new BDCitasMedicasEntities())
                {
                    // Para que el View no truene si hay error, carga siempre la lista de médicos antes de retornar View()
                    ViewBag.Medicos = (from m in db.tbMedico
                                       where m.Estado == true
                                       select new SelectListItem
                                       {
                                           Value = m.ConsecutivoMedico.ToString(),
                                           Text = m.Nombre
                                       }).ToList();

                    var validacion = db.sp_ValidarSolapeCita(
                        consecutivoMedico,
                        fecha.Date,
                        horaInicio,
                        horaFin,
                        null // citaActualId en CREAR
                    ).FirstOrDefault();

                    if ((validacion?.HayFueraHorario ?? 0) == 1)
                    {
                        ViewBag.Error = "La cita está fuera del horario disponible del médico.";
                        return View();
                    }

                    if ((validacion?.HaySolape ?? 0) == 1)
                    {
                        ViewBag.Error = "Ya existe una cita en ese horario para este médico.";
                        return View();
                    }

                    // Si llega aquí: NO hay solape y NO está fuera de horario => crear cita
                    var nuevaCita = new tbCita
                    {
                        ConsecutivoPaciente = pacienteId.Value,
                        ConsecutivoMedico = consecutivoMedico,
                        Fecha = fecha.Date,
                        HoraInicio = horaInicio,
                        HoraFin = horaFin,
                        Estado = "Programada", // OJO: debe coincidir con el CHECK de la tabla
                        Observaciones = observaciones
                    };

                    db.tbCita.Add(nuevaCita);
                    db.SaveChanges();

                    return RedirectToAction("Index");
                }
            }
            catch (Exception ex)
            {
                ViewBag.Error = "Error al crear la cita: " + ex.Message;
                using (var db = new BDCitasMedicasEntities())
                {
                    ViewBag.Medicos = (from m in db.tbMedico
                                       where m.Estado == true
                                       select new SelectListItem
                                       {
                                           Value = m.ConsecutivoMedico.ToString(),
                                           Text = m.Nombre
                                       }).ToList();
                }
                return View();
            }
        }
    }
}

