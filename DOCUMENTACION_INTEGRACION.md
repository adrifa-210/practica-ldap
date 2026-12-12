# Documentación de Integración: OpenLDAP + Apache

Práctica de despliegue de infraestructura virtual con **Vagrant**, **OpenLDAP (`slapd`)** y **Apache HTTP Server** con autenticación y autorización centralizada por grupo mediante LDAP.

---

## 1. Infraestructura y Despliegue con Vagrant

La infraestructura está definida en [Vagrantfile](Vagrantfile) utilizando la box `debian/bookworm64` y una red privada (`192.168.57.0/24`):

| Rol | Hostname | IP Privada | Provisión |
| :--- | :--- | :--- | :--- |
| Servidor DNS | `dns.adrian.test` | `192.168.57.5` | [provision/dns.sh](provision/dns.sh) |
| Servidor web (negocio) | `negocio.adrian.test` | `192.168.57.7` | [provision/negocio.sh](provision/negocio.sh) |
| Servidor LDAP | `ldap.adrian.test` | `192.168.57.8` | [provision/ldap.sh](provision/ldap.sh) |

### Adaptaciones realizadas en el entorno
- **Resolución DNS, `bind9` e IPv4 en provisión**: Durante las primeras pruebas en VirtualBox sobre Windows, las máquinas heredaban un servidor DNS no operativo antes de tener `bind9` levantado. Por ello, los scripts en `provision/` fijan temporalmente `8.8.8.8` / `1.1.1.1` y `Acquire::ForceIPv4 "true";` para instalar paquetes, configuran `bind9` en `dns` con reenviadores (`forwarders { 8.8.8.8; 1.1.1.1; };` y `OPTIONS="-u bind -4"`) y finalmente configuran `/etc/resolv.conf` apuntando a `192.168.57.5` (con `8.8.8.8` de respaldo) para resolver `adrian.test` sin perder acceso a internet.
- **Sincronización de archivos**: Para evitar que Vagrant intentara instalar `rsync` antes de corregir el DNS en la provisión, se desactivó `synced_folder` y se utilizó el provisioner `file` en [Vagrantfile](Vagrantfile) para copiar `files/` en `/vagrant/files`.

![Despliegue inicial con vagrant up](docs/img/2026-12/vagrant_up.png)

Verificación de resolución DNS de `ldap.adrian.test` desde la máquina `negocio`:

```bash
nslookup ldap.adrian.test
```

![Resolución DNS de ldap.adrian.test desde negocio](docs/img/2026-12/nslookup_ldap.png)

---

## 2. Instalación y Configuración Base de OpenLDAP (`slapd`)

Tras acceder por SSH a la máquina `ldap` (`vagrant ssh ldap`), se instalaron los paquetes `slapd` y `ldap-utils`:

```bash
sudo apt update
sudo apt install -y slapd ldap-utils
```

![Instalación de slapd y ldap-utils](docs/img/2026-12/ldap_install.png)

A continuación se reconfiguró el servicio con `sudo dpkg-reconfigure slapd` indicando:
- **Omitir configuración del servidor OpenLDAP**: `No`
- **Nombre del dominio DNS**: `adrian.test`
- **Nombre de la organización**: `Empresa S.A`
- **Contraseña de administrador**: configurada (no se incluye en la documentación por seguridad)
- **Eliminar la base de datos al purgar `slapd`**: `No`
- **Mover la base de datos antigua**: `Sí`

![Omitir configuración](docs/img/2026-12/openldap_conf.png)
![Dominio DNS adrian.test](docs/img/2026-12/dns_ldap_conf.png)
![Organización Empresa S.A](docs/img/2026-12/empresa_conf.png)
![Contraseña del administrador](docs/img/2026-12/ldap_passwd.png)
![Purgar base de datos](docs/img/2026-12/purgue_ldap.png)
![Mover base de datos antigua](docs/img/2026-12/move_database.png)
![Resultado de dpkg-reconfigure slapd](docs/img/2026-12/dpkg_conf.png)

Se verificó el nodo raíz del árbol de directorio (DIT):

```bash
sudo ldapsearch -Q -LLL -Y EXTERNAL -H ldapi:/// -b "dc=adrian,dc=test"
```

![Comprobación inicial del DIT](docs/img/2026-12/ldap_search_output.png)

---

## 3. Estructuración del Árbol de Directorio (DIT)

Se definieron las Unidades Organizativas y el grupo POSIX en `files/ldif/`:

1. **[unidades_organizativas.ldif](files/ldif/unidades_organizativas.ldif)**: crea `ou=Usuarios,dc=adrian,dc=test` y `ou=Grupos,dc=adrian,dc=test`.

```bash
ldapadd -x -D "cn=admin,dc=adrian,dc=test" -W -f /vagrant/files/ldif/unidades_organizativas.ldif
```

![Carga de unidades organizativas](docs/img/2026-12/add_new_OUs.png)

2. **[grupos.ldif](files/ldif/grupos.ldif)**: crea el grupo `cn=webusers,ou=Grupos,dc=adrian,dc=test` (`objectClass: posixGroup`, `gidNumber: 2000`) con `memberUid: jdoe`.

```bash
ldapadd -x -D "cn=admin,dc=adrian,dc=test" -W -f /vagrant/files/ldif/grupos.ldif
```

![Carga del grupo webusers](docs/img/2026-12/add_2new_OUs.png)

---

## 4. Alta de Usuarios y Validación de Credenciales

Se generó el hash `{SSHA}` de la contraseña del usuario de prueba mediante `sudo slappasswd` y se incorporó en [usuarios.ldif](files/ldif/usuarios.ldif) (`uid=jdoe,ou=Usuarios,dc=adrian,dc=test` con clases `inetOrgPerson`, `posixAccount` y `shadowAccount`).

![Generación de hash con slappasswd](docs/img/2026-12/generate_hash_secret.png)

Se cargó el usuario en el directorio y se comprobó la autenticación (`LDAP Bind`) con `ldapwhoami`:

```bash
ldapadd -x -D "cn=admin,dc=adrian,dc=test" -W -f /vagrant/files/ldif/usuarios.ldif
ldapwhoami -x -D "uid=jdoe,ou=Usuarios,dc=adrian,dc=test" -W
```

![Alta del usuario jdoe](docs/img/2026-12/add_users_OUs.png)
![Validación correcta con ldapwhoami](docs/img/2026-12/prove_credential.png)

También se verificó el rechazo de autenticación al introducir una contraseña incorrecta (`ldap_bind: Invalid credentials (49)`):

![Rechazo con contraseña incorrecta en ldapwhoami](docs/img/2026-12/invalid_ldapwhoami.png)

---

## 5. Integración de Apache con LDAP

### 5.1. Cuenta de consulta (`ldap-reader`)
Para evitar que Apache utilice la cuenta administradora (`cn=admin`), se creó [ldap-reader.ldif](files/ldif/ldap-reader.ldif) definiendo `cn=ldap-reader,dc=adrian,dc=test` (`organizationalRole` + `simpleSecurityObject`) con su contraseña cifrada en `{SSHA}` generada con `slappasswd`.

Se añadió la cuenta al directorio:

```bash
ldapadd -x -D "cn=admin,dc=adrian,dc=test" -W -f /vagrant/files/ldif/ldap-reader.ldif
```

![Alta de la cuenta ldap-reader](docs/img/2026-12/add_ldap_reader.png)

Se comprobó que `ldap-reader` tiene permisos de lectura tanto sobre el usuario `jdoe` como sobre el grupo `webusers`:

```bash
ldapsearch -x -D "cn=ldap-reader,dc=adrian,dc=test" -W \
  -b "ou=Usuarios,dc=adrian,dc=test" \
  "(&(objectClass=inetOrgPerson)(uid=jdoe))" dn uid

ldapsearch -x -D "cn=ldap-reader,dc=adrian,dc=test" -W \
  -b "cn=webusers,ou=Grupos,dc=adrian,dc=test" \
  "(objectClass=posixGroup)" cn memberUid
```

![Comprobación de búsquedas con ldap-reader](docs/img/2026-12/prove_reader_output.png)

Asimismo, se verificó la estructura completa del árbol LDAP (`dc=adrian,dc=test`) con todas las entradas creadas:

```bash
sudo ldapsearch -Q -LLL -Y EXTERNAL -H ldapi:/// -b "dc=adrian,dc=test"
```

![Consulta ldapsearch sobre el árbol completo](docs/img/2026-12/arbol_OUs_completo.png)

### 5.2. Configuración de Apache en `negocio` (`192.168.57.7`)
En la máquina `negocio` se creó el recurso protegido `/var/www/html/privado/index.html` y el fichero de configuración `/etc/apache2/conf-available/ldap-auth.conf`:

```apache
<Location "/privado">
    AuthType Basic
    AuthName "Acceso LDAP"
    AuthBasicProvider ldap
    AuthLDAPURL "ldap://192.168.57.8:389/ou=Usuarios,dc=adrian,dc=test?uid?sub?(objectClass=inetOrgPerson)"
    AuthLDAPBindDN "cn=ldap-reader,dc=adrian,dc=test"
    AuthLDAPBindPassword "<CONTRASEÑA_LDAP_READER>"
    AuthLDAPGroupAttribute memberUid
    AuthLDAPGroupAttributeIsDN off
    Require ldap-group cn=webusers,ou=Grupos,dc=adrian,dc=test
</Location>
```

#### Explicación de las directivas empleadas
- **`AuthLDAPURL`**: `ldap://192.168.57.8:389/ou=Usuarios,dc=adrian,dc=test?uid?sub?(objectClass=inetOrgPerson)`
  - **Servidor y puerto**: apunta al servidor OpenLDAP (`192.168.57.8:389`).
  - **Base DN**: `ou=Usuarios,dc=adrian,dc=test`, donde residen las cuentas de usuario.
  - **Atributo**: `uid`, campo usado para emparejar el nombre de usuario introducido en el login HTTP Basic.
  - **Alcance (`scope`)**: `sub`, búsqueda en todo el subárbol bajo `ou=Usuarios`.
  - **Filtro**: `(objectClass=inetOrgPerson)`, restringe la búsqueda a entradas de persona.
- **`AuthLDAPBindDN` y `AuthLDAPBindPassword`**: credenciales de la cuenta de solo lectura `cn=ldap-reader,dc=adrian,dc=test` con las que Apache realiza la búsqueda inicial del DN del usuario antes de validar su contraseña.
- **`AuthLDAPGroupAttribute memberUid` y `AuthLDAPGroupAttributeIsDN off`**: el grupo `webusers` es un `posixGroup`, cuyo atributo `memberUid` almacena el identificador de usuario (`jdoe`) en texto plano y no el DN completo. Desactivar `AuthLDAPGroupAttributeIsDN` permite a Apache comparar correctamente la pertenencia al grupo.
- **`Require ldap-group cn=webusers,ou=Grupos,dc=adrian,dc=test`**: restringe la autorización exclusivamente a los miembros del grupo `webusers`.

Finalmente, se protegió el fichero con permisos restringidos, se habilitaron los módulos necesarios y se recargó Apache:

```bash
sudo chmod 600 /etc/apache2/conf-available/ldap-auth.conf
sudo a2enmod ldap authnz_ldap
sudo a2enconf ldap-auth
sudo apache2ctl configtest
sudo systemctl reload apache2
```

*(Nota de seguridad: en esta práctica se utiliza HTTP y LDAP sin TLS en una red privada aislada con fines educativos; el archivo `/etc/apache2/conf-available/ldap-auth.conf` no se incluye en el repositorio Git para no exponer la contraseña en texto claro).*

---

## 6. Pruebas de Validación HTTP

Se comprobó el acceso al recurso protegido `http://192.168.57.7/privado/` tanto desde terminal con `curl` como desde navegador web:

### Pruebas con `curl`
- **Acceso autorizado (`200 OK`)** con el usuario `jdoe` perteneciente a `webusers`:

![Prueba curl acceso autorizado](docs/img/2026-12/curl_prove_http.png)

- **Acceso denegado (`401 Unauthorized`)** al introducir credenciales incorrectas:

![Prueba curl acceso no autorizado](docs/img/2026-12/curl_prove_unautorized.png)

### Pruebas en navegador (Brave)
- Solicitud de credenciales HTTP Basic (`Acceso LDAP`):

![Prompt de login en navegador](docs/img/2026-12/brave_prove_http_1.png)

- Acceso concedido tras autenticarse con `jdoe`:

![Acceso concedido en navegador](docs/img/2026-12/brave_prove_http_2_afterlogin.png)

- Rechazo `401 Unauthorized` con credenciales inválidas:

![Acceso denegado en navegador](docs/img/2026-12/brave_prove_unauthorized.png)
