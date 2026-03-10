using System.ComponentModel.DataAnnotations;

namespace ProyectoFinal.Models
{
    public class RegisterVM
    {
        [Required]
        public string Identificacion { get; set; }

        [Required]
        public string Nombre { get; set; }

        [Required, EmailAddress]
        public string CorreoElectronico { get; set; }

        [Required]
        public string Contrasenna { get; set; }

        [Required]
        public string ConfirmarContrasenna { get; set; }

        public bool Estado { get; set; }
    }
}
