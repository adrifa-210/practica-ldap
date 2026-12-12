# Práctica 4: Autenticación Centralizada con OpenLDAP y Apache

Despliegue de una infraestructura virtual con **Vagrant** y **VirtualBox** compuesta por un servidor DNS (`bind9`), un servidor de directorio **OpenLDAP (`slapd`)** y un servidor web **Apache** que autentica y autoriza usuarios de forma centralizada mediante LDAP.

> [!IMPORTANT]
> **Documentación técnica completa y capturas de verificación:**
> **[Ver DOCUMENTACION_INTEGRACION.md](DOCUMENTACION_INTEGRACION.md)**

---

## Arquitectura de Red

| Máquina | Hostname | IP Privada | Servicio |
| :--- | :--- | :--- | :--- |
| `dns` | `dns.adrian.test` | `192.168.57.5/24` | Servidor DNS (`bind9`) |
| `negocio` | `negocio.adrian.test` | `192.168.57.7/24` | Servidor Web (`apache2`) |
| `ldap` | `ldap.adrian.test` | `192.168.57.8/24` | Servidor de Directorio (`slapd`) |

---

## Estructura del Repositorio

- [Vagrantfile](Vagrantfile): definición de las tres máquinas virtuales (`debian/bookworm64`), red privada y copia de `files/` a `/vagrant/files`.
- [provision/](provision/): scripts de aprovisionamiento inicial (`dns.sh`, `negocio.sh`, `ldap.sh`), con configuración de `bind9` (reenviadores `8.8.8.8` / `1.1.1.1`) y DNS en `/etc/resolv.conf`.
- [files/ldif/](files/ldif/): ficheros LDIF para Unidades Organizativas, grupo `webusers`, usuario `jdoe` y cuenta de consulta `ldap-reader`.
- [docs/img/2026-12/](docs/img/2026-12/): capturas de pantalla de todo el proceso y las pruebas.
- **[DOCUMENTACION_INTEGRACION.md](DOCUMENTACION_INTEGRACION.md)**: guía detallada paso a paso e integración Apache–LDAP.

---

## Resumen del Proceso de la Práctica

1. **Despliegue con Vagrant**: creación de las VMs `dns`, `negocio` y `ldap`, ajustando la resolución DNS e IPv4 en la provisión para garantizar la descarga de paquetes.
2. **Instalación y configuración base de OpenLDAP**: instalación de `slapd` y `ldap-utils`, y reconfiguración para el dominio `adrian.test` (`dc=adrian,dc=test`).
3. **Estructuración del DIT**: creación de `ou=Usuarios` y `ou=Grupos`, además del grupo `posixGroup` `cn=webusers` (`gidNumber: 2000`).
4. **Alta de usuario y pruebas de bind**: generación de hash `{SSHA}` con `slappasswd`, carga de `uid=jdoe` y validación de credenciales válidas e inválidas con `ldapwhoami`.
5. **Integración de Apache con LDAP**: creación de la cuenta de solo lectura `cn=ldap-reader`, configuración de `mod_authnz_ldap` en `/etc/apache2/conf-available/ldap-auth.conf` y validación con `curl` y navegador (`200 OK` / `401 Unauthorized`).

---

## Mini Guía de Despliegue

### Requisitos previos
- [Vagrant](https://developer.hashicorp.com/vagrant) y [VirtualBox](https://www.virtualbox.org/) instalados.
- *(En Windows, si usas WSL2/Hyper-V y VirtualBox se queda bloqueado al arrancar, desactiva temporalmente el hipervisor con `bcdedit /set hypervisorlaunchtype off` y reinicia).*

### Pasos rápidos
1. **Clonar el repositorio y levantar la infraestructura**:
   ```bash
   git clone <URL_DEL_REPOSITORIO>
   cd practica4_ldap
   vagrant up
   ```
   *(Las tres máquinas quedan configuradas usando el DNS `192.168.57.5` con `8.8.8.8` de respaldo y `forwarders` en `bind9` para mantener salida a internet).*

2. **Acceder al servidor LDAP y cargar los LDIF** (en `ldap`):
   ```bash
   vagrant ssh ldap
   sudo apt update && sudo apt install -y slapd ldap-utils
   sudo dpkg-reconfigure slapd   # dominio: adrian.test
   ldapadd -x -D "cn=admin,dc=adrian,dc=test" -W -f /vagrant/files/ldif/unidades_organizativas.ldif
   ldapadd -x -D "cn=admin,dc=adrian,dc=test" -W -f /vagrant/files/ldif/grupos.ldif
   ldapadd -x -D "cn=admin,dc=adrian,dc=test" -W -f /vagrant/files/ldif/usuarios.ldif
   ldapadd -x -D "cn=admin,dc=adrian,dc=test" -W -f /vagrant/files/ldif/ldap-reader.ldif
   ```
3. **Configurar Apache** en `negocio` (`vagrant ssh negocio`) siguiendo el apartado 5 de **[DOCUMENTACION_INTEGRACION.md](DOCUMENTACION_INTEGRACION.md)**.
4. **Probar el acceso protegido**:
   ```bash
   curl -i -u jdoe http://192.168.57.7/privado/
   ```
