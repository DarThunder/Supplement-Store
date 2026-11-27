{
  description = "Entorno de desarrollo - Sistema de inventario Spring Boot + MySQL";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs {
          inherit system;
        };
      in
      {
        devShells.default = pkgs.mkShell {
          packages = with pkgs; [
            jdk21
            maven
            mysql84
            git
            curl
            jq
          ];

          JAVA_HOME = "${pkgs.jdk21}";

          DB_HOST = "localhost";
          DB_PORT = "3306";
          DB_NAME = "proyecto_db";
          DB_USER = "darthnunder";
          DB_PASS = "tu_password";

          shellHook = ''
            # Directorio local para los datos de MySQL en el proyecto
            export MYSQL_HOME="$PWD/.mysql"
            export MYSQL_DATADIR="$MYSQL_HOME/data"
            export MYSQL_UNIX_PORT="$MYSQL_HOME/mysql.sock"
            export MYSQL_PID_FILE="$MYSQL_HOME/mysql.pid"

            FIRST_TIME=false
            if [ ! -d "$MYSQL_DATADIR" ]; then
              echo "Inicializando base de datos local de MySQL..."
              mkdir -p "$MYSQL_DATADIR"
              mysqld --initialize-insecure --datadir="$MYSQL_DATADIR" > /dev/null 2>&1
              FIRST_TIME=true
            fi

            # Iniciar MySQL en segundo plano
            mysqld --datadir="$MYSQL_DATADIR" --socket="$MYSQL_UNIX_PORT" --pid-file="$MYSQL_PID_FILE" --skip-networking=0 &> "$MYSQL_HOME/mysql.log" &
            
            # Esperar a que MySQL esté listo
            echo -n "Esperando a que MySQL inicie..."
            until mysqladmin -S "$MYSQL_UNIX_PORT" ping &>/dev/null; do
              echo -n "."
              sleep 1
            done
            echo ""

            # Si es la primera vez, configuramos la base de datos, usuario y cargamos el schema.sql
            if [ "$FIRST_TIME" = true ]; then
              echo "Configurando base de datos inicial..."
              mysql -S "$MYSQL_UNIX_PORT" -u root <<EOF
                CREATE DATABASE IF NOT EXISTS $DB_NAME;
                CREATE USER IF NOT EXISTS '$DB_USER'@'%' IDENTIFIED BY '$DB_PASS';
                GRANT ALL PRIVILEGES ON $DB_NAME.* TO '$DB_USER'@'%';
                FLUSH PRIVILEGES;
EOF
              
              if [ -f "src/main/resources/schema.sql" ]; then
                echo "Cargando schema.sql..."
                mysql -S "$MYSQL_UNIX_PORT" -u root "$DB_NAME" < src/main/resources/schema.sql
              fi
            fi

            # Alias y funciones útiles
            alias mysql-start="mysqld --datadir=\"$MYSQL_DATADIR\" --socket=\"$MYSQL_UNIX_PORT\" --pid-file=\"$MYSQL_PID_FILE\" --skip-networking=0 &> \"$MYSQL_HOME/mysql.log\" & echo '🚀 MySQL iniciado'"
            alias mysql-stop="mysqladmin -S \"$MYSQL_UNIX_PORT\" shutdown && echo 'MySQL detenido'"
            alias mysql-cli="mysql -S \"$MYSQL_UNIX_PORT\" -u root"

            echo ""
            echo "========================================"
            echo "  Sistema de Inventario - Spring Boot"
            echo "========================================"
            echo ""
            echo "Variables de entorno cargadas:"
            echo "  DB_NAME: $DB_NAME"
            echo "  DB_USER: $DB_USER"
            echo ""
            echo "Comandos de MySQL disponibles:"
            echo "  mysql-start  - Encender MySQL"
            echo "  mysql-stop   - Apagar MySQL"
            echo "  mysql-cli    - Abrir consola de MySQL"
            echo ""
            echo "Comandos de la aplicación:"
            echo "  mvn spring-boot:run  - Iniciar aplicación"
            echo ""
          '';
        };
      }
    );
}