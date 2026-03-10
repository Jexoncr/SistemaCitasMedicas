using ProyectoFinal.EF;
using ProyectoFinal.Models;
using System;
using System.Data;
using System.Data.SqlClient;
using System.Linq;
using System.Net.Mail;
using System.Security.Cryptography;
using System.Text;
using System.Web.Mvc;


namespace ProyectoFinal.Controllers
{
    public class HomeController : Controller
    {

        private const int PERFIL_PACIENTE = 3; // Admin=1, Doctor=2, Paciente=3

        [HttpGet]
        [AllowAnonymous]
        public ActionResult Register()
        {
            return View(new RegisterVM { Estado = true });
        }

        [HttpPost]
        [AllowAnonymous]
        [ValidateAntiForgeryToken]
        public ActionResult Register(RegisterVM model)
        {
            if (!ModelState.IsValid) return View(model);

            if (model.Contrasenna != model.ConfirmarContrasenna)
            {
                ModelState.AddModelError("", "Las contraseñas no coinciden.");
                return View(model);
            }

            using (var db = new BDCitasMedicasEntities())
            {
                // 1) Crear usuario (paciente) usando tu SP existente
                var res = db.Database.SqlQuery<ResultadoSP>(
                    "EXEC dbo.sp_InsertUsuario @Identificacion, @Nombre, @CorreoElectronico, @Contrasenna, @Estado, @ConsecutivoPerfil",
                    new SqlParameter("@Identificacion", model.Identificacion),
                    new SqlParameter("@Nombre", model.Nombre),
                    new SqlParameter("@CorreoElectronico", model.CorreoElectronico),
                    new SqlParameter("@Contrasenna", model.Contrasenna),
                    new SqlParameter("@Estado", model.Estado),
                    new SqlParameter("@ConsecutivoPerfil", PERFIL_PACIENTE)
                    ).FirstOrDefault();

                if (res == null || res.Codigo != 1)
                {
                    ModelState.AddModelError("", res?.Mensaje ?? "No se pudo crear el usuario.");
                    return View(model);
                }

                // 2) Generar token + hash (SHA256)
                var token = Guid.NewGuid().ToString("N"); // token “raw” para el link
                var tokenHash = Sha256Bytes(token);
                var expiraUtc = DateTime.UtcNow.AddHours(24);

                var resToken = db.Database.SqlQuery<ResultadoSP>(
                    "EXEC dbo.sp_EmailConfirmacion_Crear @ConsecutivoUsuario, @TokenHash, @Expira",
                    new SqlParameter("@ConsecutivoUsuario", res.ConsecutivoUsuario),
                    new SqlParameter("@TokenHash", tokenHash),
                    new SqlParameter("@Expira", expiraUtc)
                ).FirstOrDefault();

                if (resToken == null || resToken.Codigo != 1)
                {
                    ModelState.AddModelError("", resToken?.Mensaje ?? "No se pudo crear token de confirmación.");
                    return View(model);
                }

                // 3) Enviar correo
                var link = Url.Action("ConfirmEmail", "Home", new { token = token }, protocol: Request.Url.Scheme);
                EnviarCorreoConfirmacion(model.CorreoElectronico, model.Nombre, link);

                return View("RegisterPendiente"); // vista simple: “revise su correo”
            }
        }

        [HttpGet]
        [AllowAnonymous]
        public ActionResult ConfirmEmail(string token)
        {
            if (string.IsNullOrWhiteSpace(token))
            {
                ViewBag.Error = "Token inválido.";
                return View("ConfirmEmailResult");
            }

            var tokenHash = Sha256Bytes(token);

            using (var db = new BDCitasMedicasEntities())
            {
                var pHash = new SqlParameter("@TokenHash", SqlDbType.VarBinary, 32) { Value = tokenHash };

                var res = db.Database.SqlQuery<ResultadoSP>(
                    "EXEC dbo.sp_EmailConfirmacion_Confirmar @TokenHash",
                    pHash
                ).FirstOrDefault();

                if (res == null || res.Codigo != 1)
                {
                    ViewBag.Error = res?.Mensaje ?? "No se pudo confirmar el correo.";
                    return View("ConfirmEmailResult");
                }

                ViewBag.Success = res.Mensaje ?? "Correo confirmado.";
                return View("ConfirmEmailResult");
            }
        }


        private static byte[] Sha256Bytes(string input)
        {
            using (var sha = SHA256.Create())
                return sha.ComputeHash(Encoding.UTF8.GetBytes(input));
        }

        private static void EnviarCorreoConfirmacion(string toEmail, string nombre, string link)
        {
            // Simple (SMTP). Configúralo con tus credenciales reales.
            var msg = new MailMessage();
            msg.To.Add(toEmail);
            msg.Subject = "Confirma tu correo - Citas Médicas";
            msg.IsBodyHtml = true;
            msg.Body = $@"
                <h3>Hola {nombre}</h3>
                <p>Confirma tu correo haciendo clic aquí:</p>
                <p><a href='{link}'>Confirmar correo</a></p>
                <p>Este link expira en 24 horas.</p>";

            using (var smtp = new SmtpClient())
            {
                smtp.Send(msg);
            }
        }

        // POST: /Home/Index
        [HttpPost]
        [ValidateAntiForgeryToken]
        public ActionResult Index(string correo, string contrasenna)
        {
            if (string.IsNullOrWhiteSpace(correo) || string.IsNullOrWhiteSpace(contrasenna))
            {
                ViewBag.Error = "Ingrese correo y contraseña.";
                return View();
            }

            using (var db = new BDCitasMedicasEntities())
            {
                var user = (from u in db.tbUsuario
                            join p in db.tbPerfil on u.ConsecutivoPerfil equals p.ConsecutivoPerfil
                            where u.CorreoElectronico == correo
                               && u.Contrasenna == contrasenna
                               && u.Estado == true
                            select new
                            {
                                u.ConsecutivoUsuario,
                                u.Nombre,
                                Perfil = p.Nombre
                            }).FirstOrDefault();

                if (user == null)
                {
                    ViewBag.Error = "Credenciales inválidas o usuario inactivo.";
                    return View();
                }

                // Sesión al estilo profe
                Session["ConsecutivoUsuario"] = user.ConsecutivoUsuario;
                Session["NombreUsuario"] = user.Nombre;
                Session["PerfilUsuario"] = user.Perfil;  // "Admin" | "Doctor" | "Paciente"

                return RedirectToAction("Landing");
            }
        }

        public ActionResult Index()
        {
            return View();
        }

        

        public ActionResult Login()
        {
            return View();
        }

        // Landing que depende del rol 
        public ActionResult Landing()
        {
            var rol = (Session["PerfilUsuario"] as string ?? "").Trim().ToLowerInvariant();
            if (string.IsNullOrEmpty(rol)) return RedirectToAction("Index");

            switch (rol)
            {
                case "admin":
                    return View("LandingAdmin");

                case "doctor":
                    return View("LandingDoctor");

                case "paciente":
                    return View("LandingPaciente");

                default:
                    return RedirectToAction("Index");
            }
        }

        public ActionResult Logout()
        {
            Session.Clear();
            Session.Abandon();
            return RedirectToAction("Index");
        }

        

    }
}