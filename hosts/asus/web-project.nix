<<<<<<< HEAD
# web-project hosting — Apache + PHP + MariaDB over the tailnet.
#
# The application itself lives in /srv/web-project (deployed from the private
# web-project checkout); there is no app code in this file. Port 80 already
# belongs to nginx's service index, so Apache listens on 8080. Nothing here
# touches nginx.
#
# The database account is `wwwrun`@`localhost` with unix_socket auth: the PHP
# worker and MariaDB talk over the local socket, so no database password is
# stored in this public repository.
{pkgs, ...}: {
  services.mysql = {
    enable = true;
    package = pkgs.mariadb;
    ensureDatabases = ["web_project"];
    ensureUsers = [
      {
        name = "wwwrun";
        ensurePermissions = {
          "web_project.*" = "ALL PRIVILEGES";
        };
      }
    ];
  };

  services.phpfpm.pools.web = {
    user = "wwwrun";
    group = "wwwrun";
    settings = {
      # php-fpm creates the socket as root before dropping privileges; make
      # sure Apache's wwwrun user can connect to it.
      "listen.owner" = "wwwrun";
      "listen.group" = "wwwrun";
      "listen.mode" = "0660";
      "pm" = "dynamic";
      "pm.max_children" = 5;
      "pm.start_servers" = 2;
      "pm.min_spare_servers" = 1;
      "pm.max_spare_servers" = 3;
      "catch_workers_output" = "yes";
    };
    # m4/config.php reads these. The account uses unix_socket auth, so the
    # password is ignored by MariaDB; it still has to be non-empty because
    # php-fpm rejects `env[...] = ""`.
    phpEnv = {
      DB_HOST = "localhost";
      DB_PORT = "3306";
      DB_NAME = "web_project";
      DB_USER = "wwwrun";
      DB_PASS = "unix_socket";
      APP_URL = "http://100.92.54.61:8080";
      APP_DEBUG = "0";

      # Outgoing mail. This is a Gmail account; the password is an App
      # Password stored in a file only wwwrun can read, never in this repo
      # (Nix store paths and the Git history are public).
      SMTP_HOST = "smtp.gmail.com";
      SMTP_PORT = "587";
      SMTP_SECURE = "tls";
      SMTP_USER = "alhammad5057@gmail.com";
      SMTP_PASS_FILE = "/srv/web-project/.smtp-pass";
      MAIL_FROM = "alhammad5057@gmail.com";
      MAIL_FROM_NAME = "KFU Web Project";
    };
  };

  services.httpd = {
    enable = true;
    adminAddr = "mugdad02@tutamail.com";
    extraModules = ["proxy_fcgi"];
    virtualHosts.web-project = {
      listen = [
        {
          ip = "0.0.0.0";
          port = 8080;
        }
      ];
      # Serve the PHP application directly at the root URL; the old static
      # mock pages in /srv/web-project are no longer the entry point.
      documentRoot = "/srv/web-project/m4";
      locations."/".index = "index.php";
      extraConfig = ''
        # Apache normally hides the Authorization header from CGI/FastCGI.
        # Re-expose it so admin.php can read it as HTTP_AUTHORIZATION and
        # validate the Basic Auth username/password against the database.
        SetEnvIf Authorization "(.*)" HTTP_AUTHORIZATION=$1

        <FilesMatch "\.php$">
          SetHandler "proxy:unix:/run/phpfpm/web.sock|fcgi://localhost/"
        </FilesMatch>
      '';
    };
  };

  networking.firewall.interfaces."tailscale0".allowedTCPPorts = [8080];

  # The same PHP the pool runs, for `m4/install.php` and the SQL exercises.
  environment.systemPackages = [pkgs.php];
}
||||||| 718026f
=======
# web-project hosting — Apache + PHP + MariaDB over the tailnet.
#
# The application itself lives in /srv/web-project (deployed from the private
# web-project checkout); there is no app code in this file. Port 80 already
# belongs to nginx's service index, so Apache listens on 8080. Nothing here
# touches nginx.
#
# The database account is `wwwrun`@`localhost` with unix_socket auth: the PHP
# worker and MariaDB talk over the local socket, so no database password is
# stored in this public repository.
{pkgs, ...}: {
  services.mysql = {
    enable = true;
    package = pkgs.mariadb;
    ensureDatabases = ["web_project"];
    ensureUsers = [
      {
        name = "wwwrun";
        ensurePermissions = {
          "web_project.*" = "ALL PRIVILEGES";
        };
      }
    ];
  };

  services.phpfpm.pools.web = {
    user = "wwwrun";
    group = "wwwrun";
    settings = {
      # php-fpm creates the socket as root before dropping privileges; make
      # sure Apache's wwwrun user can connect to it.
      "listen.owner" = "wwwrun";
      "listen.group" = "wwwrun";
      "listen.mode" = "0660";
      "pm" = "dynamic";
      "pm.max_children" = 5;
      "pm.start_servers" = 2;
      "pm.min_spare_servers" = 1;
      "pm.max_spare_servers" = 3;
      "catch_workers_output" = "yes";
    };
    # php/config.php reads these. The account uses unix_socket auth, so the
    # password is ignored by MariaDB; it still has to be non-empty because
    # php-fpm rejects `env[...] = ""`.
    phpEnv = {
      DB_HOST = "localhost";
      DB_PORT = "3306";
      DB_NAME = "web_project";
      DB_USER = "wwwrun";
      DB_PASS = "unix_socket";
      APP_URL = "http://100.92.54.61:8080";
      APP_DEBUG = "0";

      # Outgoing mail. This is a Gmail account; the password is an App
      # Password stored in a file only wwwrun can read, never in this repo
      # (Nix store paths and the Git history are public).
      SMTP_HOST = "smtp.gmail.com";
      SMTP_PORT = "587";
      SMTP_SECURE = "tls";
      SMTP_USER = "alhammad5057@gmail.com";
      SMTP_PASS_FILE = "/srv/web-project/.smtp-pass";
      MAIL_FROM = "alhammad5057@gmail.com";
      MAIL_FROM_NAME = "KFU Web Project";
    };
  };

  services.httpd = {
    enable = true;
    adminAddr = "mugdad02@tutamail.com";
    extraModules = ["proxy_fcgi"];
    virtualHosts.web-project = {
      listen = [
        {
          ip = "0.0.0.0";
          port = 8080;
        }
      ];
      # Serve the PHP application directly at the root URL; the old static
      # mock pages in /srv/web-project are no longer the entry point.
      documentRoot = "/srv/web-project/php";
      locations."/".index = "index.php";
      extraConfig = ''
        # Apache normally hides the Authorization header from CGI/FastCGI.
        # Re-expose it so admin.php can read it as HTTP_AUTHORIZATION and
        # validate the Basic Auth username/password against the database.
        SetEnvIf Authorization "(.*)" HTTP_AUTHORIZATION=$1

        <FilesMatch "\.php$">
          SetHandler "proxy:unix:/run/phpfpm/web.sock|fcgi://localhost/"
        </FilesMatch>
      '';
    };
  };

  networking.firewall.interfaces."tailscale0".allowedTCPPorts = [8080];

  # The same PHP the pool runs, for `php/install.php` and the SQL exercises.
  environment.systemPackages = [pkgs.php];
}
>>>>>>> refs/remotes/origin/main
