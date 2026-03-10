using ProyectoFinal.EF;
using System;
using System.Linq;
using System.Web;
using System.Web.Mvc;
using ProyectoFinal.Filters;

namespace ProyectoFinal.Controllers
{
    [NoCache]
    public class PacientesController : Controller
    {
        // Verificar que solo Admin tenga acceso
        private bool EsAdmin()
        {
            var perfil = Session["PerfilUsuario"] as string ?? "";
            return perfil.Equals("Admin", StringComparison.OrdinalIgnoreCase);
        }

        // Verificar que sea Doctor
        private bool EsDoctor()
        {
            var perfil = Session["PerfilUsuario"] as string ?? "";
            return perfil.Equals("Doctor", StringComparison.OrdinalIgnoreCase);
        }

        // Verificar que sea Paciente
        private bool EsPaciente()
        {
            var perfil = Session["PerfilUsuario"] as string ?? "";
            return perfil.Equals("Paciente", StringComparison.OrdinalIgnoreCase);
        }

        // Obtener el ID del paciente desde la sesión
        private int? ObtenerPacienteId()
        {
            return Session["ConsecutivoUsuario"] as int?;
        }

        // Obtener el ID del médico desde la sesión (sin crear contexto nuevo)
        private int? ObtenerMedicoId(BDCitasMedicasEntities db)
        {
            var usuarioId = Session["ConsecutivoUsuario"] as int?;
            if (usuarioId == null) return null;

            var medico = db.tbMedico
                .Where(m => m.ConsecutivoUsuario == usuarioId.Value)
                .FirstOrDefault();

            return medico?.ConsecutivoMedico;
        }

        // GET: Pacientes
        public ActionResult Index(string buscar = "")
        {
            if (!EsAdmin())
            {
                return RedirectToAction("Index", "Home");
            }

            using (var db = new BDCitasMedicasEntities())
            {
                var perfilPaciente = db.tbPerfil
                    .Where(p => p.Nombre == "Paciente")
                    .FirstOrDefault();

                if (perfilPaciente == null)
                {
                    ViewBag.Error = "No se encontró el perfil de Paciente.";
                    return View();
                }

                var query = from u in db.tbUsuario
                           where u.ConsecutivoPerfil == perfilPaciente.ConsecutivoPerfil
                           select u;

                // Búsqueda por nombre, identificación o correo
                if (!string.IsNullOrWhiteSpace(buscar))
                {
                    buscar = buscar.Trim();
                    query = query.Where(u => 
                        u.Nombre.Contains(buscar) ||
                        u.Identificacion.Contains(buscar) ||
                        u.CorreoElectronico.Contains(buscar)
                    );
                }

                var pacientes = query
                    .OrderBy(u => u.Nombre)
                    .ToList();

                ViewBag.Buscar = buscar;
                return View(pacientes);
            }
        }

        // GET: Pacientes/Crear
        public ActionResult Crear()
        {
            if (!EsAdmin())
            {
                return RedirectToAction("Index", "Home");
            }

            return View();
        }

        // POST: Pacientes/Crear
        [HttpPost]
        [ValidateAntiForgeryToken]
        public ActionResult Crear(string identificacion, string nombre, string correoElectronico, string contrasenna, bool estado = true)
        {
            if (!EsAdmin())
            {
                return RedirectToAction("Index", "Home");
            }

            // Validaciones
            if (string.IsNullOrWhiteSpace(identificacion))
            {
                ViewBag.Error = "La identificación es requerida.";
                return View();
            }

            if (string.IsNullOrWhiteSpace(nombre))
            {
                ViewBag.Error = "El nombre es requerido.";
                return View();
            }

            if (string.IsNullOrWhiteSpace(correoElectronico))
            {
                ViewBag.Error = "El correo electrónico es requerido.";
                return View();
            }

            if (string.IsNullOrWhiteSpace(contrasenna))
            {
                ViewBag.Error = "La contraseña es requerida.";
                return View();
            }

            // Validar formato de correo básico
            if (!correoElectronico.Contains("@") || !correoElectronico.Contains("."))
            {
                ViewBag.Error = "El formato del correo electrónico no es válido.";
                return View();
            }

            try
            {
                using (var db = new BDCitasMedicasEntities())
                {
                    // Validar que la identificación no exista
                    if (db.tbUsuario.Any(u => u.Identificacion == identificacion.Trim()))
                    {
                        ViewBag.Error = "Ya existe un usuario con esa identificación.";
                        return View();
                    }

                    // Validar que el correo no exista
                    if (db.tbUsuario.Any(u => u.CorreoElectronico == correoElectronico.Trim()))
                    {
                        ViewBag.Error = "Ya existe un usuario con ese correo electrónico.";
                        return View();
                    }

                    // Obtener perfil de Paciente
                    var perfilPaciente = db.tbPerfil
                        .Where(p => p.Nombre == "Paciente")
                        .FirstOrDefault();

                    if (perfilPaciente == null)
                    {
                        ViewBag.Error = "No se encontró el perfil de Paciente.";
                        return View();
                    }

                    var nuevoPaciente = new tbUsuario
                    {
                        Identificacion = identificacion.Trim(),
                        Nombre = nombre.Trim(),
                        CorreoElectronico = correoElectronico.Trim().ToLower(),
                        Contrasenna = contrasenna,
                        Estado = estado,
                        ConsecutivoPerfil = perfilPaciente.ConsecutivoPerfil
                    };

                    db.tbUsuario.Add(nuevoPaciente);
                    db.SaveChanges();

                    return RedirectToAction("Index");
                }
            }
            catch (Exception ex)
            {
                ViewBag.Error = "Error al crear el paciente: " + ex.Message;
                return View();
            }
        }

        // GET: Pacientes/Editar/5
        public ActionResult Editar(int? id)
        {
            if (!EsAdmin())
            {
                return RedirectToAction("Index", "Home");
            }

            if (id == null)
            {
                return RedirectToAction("Index");
            }

            using (var db = new BDCitasMedicasEntities())
            {
                var paciente = db.tbUsuario.Find(id);
                if (paciente == null)
                {
                    ViewBag.Error = "Paciente no encontrado.";
                    return RedirectToAction("Index");
                }

                // Verificar que sea un paciente
                var perfilPaciente = db.tbPerfil
                    .Where(p => p.Nombre == "Paciente")
                    .FirstOrDefault();

                if (paciente.ConsecutivoPerfil != perfilPaciente?.ConsecutivoPerfil)
                {
                    ViewBag.Error = "El usuario no es un paciente.";
                    return RedirectToAction("Index");
                }

                return View(paciente);
            }
        }

        // POST: Pacientes/Editar/5
        [HttpPost]
        [ValidateAntiForgeryToken]
        public ActionResult Editar(int id, string nombre, string correoElectronico, string contrasenna, bool? estado)
        {
            if (!EsAdmin())
            {
                return RedirectToAction("Index", "Home");
            }

            // Validaciones
            if (string.IsNullOrWhiteSpace(nombre))
            {
                ViewBag.Error = "El nombre es requerido.";
                return View();
            }

            if (string.IsNullOrWhiteSpace(correoElectronico))
            {
                ViewBag.Error = "El correo electrónico es requerido.";
                return View();
            }

            // Validar formato de correo básico
            if (!correoElectronico.Contains("@") || !correoElectronico.Contains("."))
            {
                ViewBag.Error = "El formato del correo electrónico no es válido.";
                return View();
            }

            try
            {
                using (var db = new BDCitasMedicasEntities())
                {
                    var paciente = db.tbUsuario.Find(id);
                    if (paciente == null)
                    {
                        ViewBag.Error = "Paciente no encontrado.";
                        return RedirectToAction("Index");
                    }

                    // Validar que el correo no esté en uso por otro usuario
                    if (db.tbUsuario.Any(u => u.CorreoElectronico == correoElectronico.Trim() && u.ConsecutivoUsuario != id))
                    {
                        ViewBag.Error = "Ya existe otro usuario con ese correo electrónico.";
                        return View(paciente);
                    }

                    // Actualizar datos (no permitir cambiar identificación)
                    paciente.Nombre = nombre.Trim();
                    paciente.CorreoElectronico = correoElectronico.Trim().ToLower();
                    paciente.Estado = estado ?? false; // Si es null, asumir false

                    // Solo actualizar contraseña si se proporcionó una nueva
                    if (!string.IsNullOrWhiteSpace(contrasenna))
                    {
                        paciente.Contrasenna = contrasenna;
                    }

                    db.SaveChanges();

                    return RedirectToAction("Index");
                }
            }
            catch (Exception ex)
            {
                ViewBag.Error = "Error al actualizar el paciente: " + ex.Message;
                using (var db = new BDCitasMedicasEntities())
                {
                    var paciente = db.tbUsuario.Find(id);
                    return View(paciente);
                }
            }
        }

        // GET: Pacientes/Detalles/5
        public ActionResult Detalles(int? id)
        {
            if (!EsAdmin())
            {
                return RedirectToAction("Index", "Home");
            }

            if (id == null)
            {
                return RedirectToAction("Index");
            }

            using (var db = new BDCitasMedicasEntities())
            {
                var paciente = db.tbUsuario.Find(id);
                if (paciente == null)
                {
                    ViewBag.Error = "Paciente no encontrado.";
                    return RedirectToAction("Index");
                }

                // Verificar que sea un paciente
                var perfilPaciente = db.tbPerfil
                    .Where(p => p.Nombre == "Paciente")
                    .FirstOrDefault();

                if (paciente.ConsecutivoPerfil != perfilPaciente?.ConsecutivoPerfil)
                {
                    ViewBag.Error = "El usuario no es un paciente.";
                    return RedirectToAction("Index");
                }

                // Obtener citas del paciente
                var citas = db.tbCita
                    .Where(c => c.ConsecutivoPaciente == id)
                    .OrderByDescending(c => c.Fecha)
                    .ThenByDescending(c => c.HoraInicio)
                    .ToList();

                ViewBag.Citas = citas;

                // Estadísticas básicas
                ViewBag.TotalCitas = citas.Count;
                ViewBag.CitasProgramadas = citas.Count(c => c.Estado == "Programada" || c.Estado == "Reprogramada");
                ViewBag.CitasCompletadas = citas.Count(c => c.Estado == "Completada");
                ViewBag.CitasCanceladas = citas.Count(c => c.Estado == "Cancelada");

                return View(paciente);
            }
        }

        // ========== MÉTODOS PARA DOCTOR ==========

        // GET: Pacientes/MisPacientes - Lista de pacientes que tienen citas con el doctor
        public ActionResult MisPacientes(string buscar = "")
        {
            if (!EsDoctor())
            {
                return RedirectToAction("Index", "Home");
            }

            using (var db = new BDCitasMedicasEntities())
            {
                var medicoId = ObtenerMedicoId(db);
                if (medicoId == null)
                {
                    ViewBag.Error = "No se encontró información del médico. Verifique que su usuario esté asociado a un médico.";
                    return View();
                }
                // Obtener pacientes únicos que tienen citas con este médico
                var pacientesIds = db.tbCita
                    .Where(c => c.ConsecutivoMedico == medicoId.Value)
                    .Select(c => c.ConsecutivoPaciente)
                    .Distinct()
                    .ToList();

                var query = from u in db.tbUsuario
                           where pacientesIds.Contains(u.ConsecutivoUsuario)
                           select u;

                // Búsqueda por nombre, identificación o correo
                if (!string.IsNullOrWhiteSpace(buscar))
                {
                    buscar = buscar.Trim();
                    query = query.Where(u =>
                        u.Nombre.Contains(buscar) ||
                        u.Identificacion.Contains(buscar) ||
                        u.CorreoElectronico.Contains(buscar)
                    );
                }

                var pacientes = query
                    .OrderBy(u => u.Nombre)
                    .ToList();

                // Agregar información de última cita y total de citas para cada paciente
                foreach (var paciente in pacientes)
                {
                    var citasPaciente = db.tbCita
                        .Where(c => c.ConsecutivoPaciente == paciente.ConsecutivoUsuario 
                                 && c.ConsecutivoMedico == medicoId.Value)
                        .OrderByDescending(c => c.Fecha)
                        .ThenByDescending(c => c.HoraInicio)
                        .ToList();

                    ViewData[$"TotalCitas_{paciente.ConsecutivoUsuario}"] = citasPaciente.Count;
                    ViewData[$"UltimaCita_{paciente.ConsecutivoUsuario}"] = citasPaciente.FirstOrDefault();
                }

                ViewBag.Buscar = buscar;
                ViewBag.MedicoId = medicoId.Value;
                return View(pacientes);
            }
        }

        // GET: Pacientes/DetallesDoctor/5 - Detalles de paciente para Doctor (solo si tiene citas con el doctor)
        public ActionResult DetallesDoctor(int? id)
        {
            if (!EsDoctor())
            {
                return RedirectToAction("Index", "Home");
            }

            if (id == null)
            {
                return RedirectToAction("MisPacientes");
            }

            using (var db = new BDCitasMedicasEntities())
            {
                var medicoId = ObtenerMedicoId(db);
                if (medicoId == null)
                {
                    ViewBag.Error = "No se encontró información del médico. Verifique que su usuario esté asociado a un médico.";
                    return RedirectToAction("MisPacientes");
                }
                // Verificar que el paciente tenga citas con este médico
                var tieneCitas = db.tbCita
                    .Any(c => c.ConsecutivoPaciente == id.Value && c.ConsecutivoMedico == medicoId.Value);

                if (!tieneCitas)
                {
                    ViewBag.Error = "No tiene acceso a la información de este paciente.";
                    return RedirectToAction("MisPacientes");
                }

                var paciente = db.tbUsuario.Find(id);
                if (paciente == null)
                {
                    ViewBag.Error = "Paciente no encontrado.";
                    return RedirectToAction("MisPacientes");
                }

                // Verificar que sea un paciente
                var perfilPaciente = db.tbPerfil
                    .Where(p => p.Nombre == "Paciente")
                    .FirstOrDefault();

                if (paciente.ConsecutivoPerfil != perfilPaciente?.ConsecutivoPerfil)
                {
                    ViewBag.Error = "El usuario no es un paciente.";
                    return RedirectToAction("MisPacientes");
                }

                // Obtener solo las citas de este paciente con este médico
                var citas = db.tbCita
                    .Where(c => c.ConsecutivoPaciente == id.Value && c.ConsecutivoMedico == medicoId.Value)
                    .OrderByDescending(c => c.Fecha)
                    .ThenByDescending(c => c.HoraInicio)
                    .ToList();

                ViewBag.Citas = citas;
                ViewBag.EsDoctor = true; // Flag para la vista

                // Estadísticas básicas (solo citas con este médico)
                ViewBag.TotalCitas = citas.Count;
                ViewBag.CitasProgramadas = citas.Count(c => c.Estado == "Programada" || c.Estado == "Reprogramada");
                ViewBag.CitasCompletadas = citas.Count(c => c.Estado == "Completada");
                ViewBag.CitasCanceladas = citas.Count(c => c.Estado == "Cancelada");

                return View("Detalles", paciente);
            }
        }

        // ========== MÉTODOS PARA PACIENTE ==========

        // GET: Pacientes/MiPerfil - Ver su propio perfil
        [HttpGet]
        public ActionResult MiPerfil()
        {
            if (!EsPaciente())
            {
                return RedirectToAction("Index", "Home");
            }

            var pacienteId = ObtenerPacienteId();
            if (pacienteId == null)
            {
                return RedirectToAction("Index", "Home");
            }

            using (var db = new BDCitasMedicasEntities())
            {
                var paciente = db.tbUsuario.Find(pacienteId.Value);
                if (paciente == null)
                {
                    ViewBag.Error = "No se encontró información del paciente.";
                    return RedirectToAction("Index", "Home");
                }

                // Verificar que sea un pacient
                var perfilPaciente = db.tbPerfil
                    .Where(p => p.Nombre == "Paciente")
                    .FirstOrDefault();

                if (paciente.ConsecutivoPerfil != perfilPaciente?.ConsecutivoPerfil)
                {
                    ViewBag.Error = "El usuario no es un paciente.";
                    return RedirectToAction("Index", "Home");
                }

                // Obtener todas las citas del paciente
                var citas = db.tbCita
                    .Where(c => c.ConsecutivoPaciente == pacienteId.Value)
                    .OrderByDescending(c => c.Fecha)
                    .ThenByDescending(c => c.HoraInicio)
                    .ToList();

                ViewBag.Citas = citas;
                ViewBag.EsPaciente = true; // Flag para la vista

                // Estadísticas básicas
                ViewBag.TotalCitas = citas.Count;
                ViewBag.CitasProgramadas = citas.Count(c => c.Estado == "Programada" || c.Estado == "Reprogramada");
                ViewBag.CitasCompletadas = citas.Count(c => c.Estado == "Completada");
                ViewBag.CitasCanceladas = citas.Count(c => c.Estado == "Cancelada");

                return View("Detalles", paciente);
            }
        }

        // GET: Pacientes/EditarMiPerfil - Editar su propia información
        public ActionResult EditarMiPerfil()
        {
            if (!EsPaciente())
            {
                return RedirectToAction("Index", "Home");
            }

            var pacienteId = ObtenerPacienteId();
            if (pacienteId == null)
            {
                return RedirectToAction("Index", "Home");
            }

            using (var db = new BDCitasMedicasEntities())
            {
                var paciente = db.tbUsuario.Find(pacienteId.Value);
                if (paciente == null)
                {
                    ViewBag.Error = "No se encontró información del paciente.";
                    return RedirectToAction("MiPerfil");
                }

                // Verificar que sea un paciente
                var perfilPaciente = db.tbPerfil
                    .Where(p => p.Nombre == "Paciente")
                    .FirstOrDefault();

                if (paciente.ConsecutivoPerfil != perfilPaciente?.ConsecutivoPerfil)
                {
                    ViewBag.Error = "El usuario no es un paciente.";
                    return RedirectToAction("MiPerfil");
                }

                ViewBag.EsPaciente = true; // Flag para la vista
                return View("Editar", paciente);
            }
        }

        // POST: Pacientes/EditarMiPerfil - Actualizar su propia información
        [HttpPost]
        [ValidateAntiForgeryToken]
        public ActionResult EditarMiPerfil(int id, string nombre, string correoElectronico, string contrasenna)
        {
            if (!EsPaciente())
            {
                return RedirectToAction("Index", "Home");
            }

            var pacienteId = ObtenerPacienteId();
            if (pacienteId == null || pacienteId.Value != id)
            {
                ViewBag.Error = "No tiene permiso para editar este perfil.";
                return RedirectToAction("MiPerfil");
            }

            // Validaciones
            if (string.IsNullOrWhiteSpace(nombre))
            {
                ViewBag.Error = "El nombre es requerido.";
                using (var db = new BDCitasMedicasEntities())
                {
                    var paciente = db.tbUsuario.Find(id);
                    ViewBag.EsPaciente = true;
                    return View("Editar", paciente);
                }
            }

            if (string.IsNullOrWhiteSpace(correoElectronico))
            {
                ViewBag.Error = "El correo electrónico es requerido.";
                using (var db = new BDCitasMedicasEntities())
                {
                    var paciente = db.tbUsuario.Find(id);
                    ViewBag.EsPaciente = true;
                    return View("Editar", paciente);
                }
            }

            // Validar formato de correo básico
            if (!correoElectronico.Contains("@") || !correoElectronico.Contains("."))
            {
                ViewBag.Error = "El formato del correo electrónico no es válido.";
                using (var db = new BDCitasMedicasEntities())
                {
                    var paciente = db.tbUsuario.Find(id);
                    ViewBag.EsPaciente = true;
                    return View("Editar", paciente);
                }
            }

            try
            {
                using (var db = new BDCitasMedicasEntities())
                {
                    var paciente = db.tbUsuario.Find(id);
                    if (paciente == null)
                    {
                        ViewBag.Error = "Paciente no encontrado.";
                        return RedirectToAction("MiPerfil");
                    }

                    // Validar que el correo no esté en uso por otro usuario
                    if (db.tbUsuario.Any(u => u.CorreoElectronico == correoElectronico.Trim() && u.ConsecutivoUsuario != id))
                    {
                        ViewBag.Error = "Ya existe otro usuario con ese correo electrónico.";
                        ViewBag.EsPaciente = true;
                        return View("Editar", paciente);
                    }

                    // Actualizar datos (NO permitir cambiar identificación ni estado - solo Admin puede)
                    paciente.Nombre = nombre.Trim();
                    paciente.CorreoElectronico = correoElectronico.Trim().ToLower();

                    // Solo actualizar contraseña si se proporcionó una nueva
                    if (!string.IsNullOrWhiteSpace(contrasenna))
                    {
                        paciente.Contrasenna = contrasenna;
                    }

                    db.SaveChanges();

                    // Actualizar nombre en sesión
                    Session["NombreUsuario"] = paciente.Nombre;

                    return RedirectToAction("MiPerfil");
                }
            }
            catch (Exception ex)
            {
                ViewBag.Error = "Error al actualizar el perfil: " + ex.Message;
                using (var db = new BDCitasMedicasEntities())
                {
                    var paciente = db.tbUsuario.Find(id);
                    ViewBag.EsPaciente = true;
                    return View("Editar", paciente);
                }
            }
        }
    }
}

