# User-land Apache Setup

## Overview

This guide describes how to set up a fully user-space Apache HTTPD installation in your home directory, with colored log support and no reliance on system directories or root privileges. All configs, binaries, and runtime files are migrated out of system locations. Service management is handled via user systemd, and all paths, permissions, and environment variables are user-space only.

The goal of this setup is to simplify the use of personal access tokens and running user processes with Apache. The ability to view colored logs is a nice bonus.

---

## 1. Build and Install Apache from Source

The only modification to the Apache source (`~/src/httpd-2.4.65`) allows for colored logs to be written by disabling the security feature preventing non-ASCII output. All other goals will be achieved by putting files in the right places and changing configuration.

### Download and Build Apache 2.4.65

Download the latest Apache source and build it for userland installation:

```sh
cd ~/src
curl -O https://dlcdn.apache.org/httpd/httpd-2.4.65.tar.gz
curl -O https://downloads.apache.org/httpd/httpd-2.4.65.tar.gz.sha256
sha256sum -c httpd-2.4.65.tar.gz.sha256
tar -xzf httpd-2.4.65.tar.gz
cd httpd-2.4.65
```

### Apply Colored Log Patch (Optional)

To enable true colored log support, apply the patch to the source code before compiling:

```bash
# In ~/src/httpd-2.4.65/server/log.c, add this line after the initial includes:
# You can do this manually with an editor, or use this sed command:
sed -i '/#include "apr_lib.h"/a #define AP_UNSAFE_ERROR_LOG_UNESCAPED' server/log.c
```

This patch disables the safety feature that normally escapes non-ASCII characters, allowing ANSI color codes to pass through unchanged.

### Configure and Build

Configure Apache for userland installation with all modules enabled:

```sh
./configure \
  --prefix=$HOME/opt/apache2 \
  --enable-modules=all \
  --enable-mods-shared=all \
  --with-apr=/usr/bin/apr-1-config \
  --with-apr-util=/usr/bin/apu-1-config \
  --with-pcre=/usr/bin/pcre2-config \
  --enable-ssl \
  --enable-rewrite \
  --enable-so \
  --sysconfdir=$HOME/etc/apache2

make -j$(nproc)
make install
```

This will install Apache 2.4.65 binaries to `~/opt/apache2` and configuration templates to `~/etc/apache2`.

### Check for Dependencies

To check which system libraries your binaries depend on (without installing), use:

```sh
ldd ~/opt/apache2/sbin/apache2
```

Install any missing libraries using your package manager if needed.

## 2. Mask the System Apache
- Prevent the system Apache from starting:
  ```sh
  sudo systemctl stop apache2
  sudo systemctl disable apache2
  sudo systemctl mask apache2
  ```

## 3. Copy and Relocate Configs
- Copy `/etc/apache2` to your home directory:
  ```sh
  rsync -a /etc/apache2/ ~/etc/apache2/
  ```
- Copy required data files:
  ```sh
  cp /etc/mime.types ~/etc/apache2/
  cp /etc/apache2/magic ~/etc/apache2/
  ```

## 4. Patch All Absolute Paths and Variables

When upgrading from system packages to source-built Apache, you'll need to update module configurations:

### Update Module Paths
Update all module load paths to point to the new userland location:
```sh
find ~/etc/apache2/mods-available -name "*.load" -exec sed -i 's|/usr/lib/apache2/modules/|~/opt/apache2/modules/|g' {} \;
find ~/etc/apache2/ -type f -name "*.conf" -exec sed -i 's|/usr/lib/apache2/modules/|~/opt/apache2/modules/|g' {} \;
```

### Handle MPM Module Conflicts
Apache 2.4.65 has the Event MPM statically compiled, so disable any shared MPM modules:
```sh
cd ~/etc/apache2/mods-enabled
rm -f mpm_*.load mpm_*.conf
```

### Fix System Variable References
Replace remaining system Apache variables with userland paths:
```sh
# Fix APACHE_RUN_DIR references in module configurations
sed -i 's|${APACHE_RUN_DIR}|'$HOME'/var/run/apache2|g' ~/etc/apache2/mods-available/ssl.conf ~/etc/apache2/mods-available/cgid.conf ~/etc/apache2/mods-enabled/ssl.conf

# Create necessary runtime directories
mkdir -p ~/var/run/apache2/socks
```

### Create Missing Essential Modules
Some essential modules may not have configuration files. Create them:
```sh
# Log configuration module
echo 'LoadModule log_config_module ~/opt/apache2/modules/mod_log_config.so' > ~/etc/apache2/mods-available/log_config.load
ln -s ../mods-available/log_config.load ~/etc/apache2/mods-enabled/log_config.load

# Unix process control module  
echo 'LoadModule unixd_module ~/opt/apache2/modules/mod_unixd.so' > ~/etc/apache2/mods-available/unixd.load
ln -s ../mods-available/unixd.load ~/etc/apache2/mods-enabled/unixd.load

# Log I/O module (for %O format in LogFormat)
echo 'LoadModule logio_module ~/opt/apache2/modules/mod_logio.so' > ~/etc/apache2/mods-available/logio.load  
ln -s ../mods-available/logio.load ~/etc/apache2/mods-enabled/logio.load
```
- Edit all config files in `~/etc/apache2/`:
  - Change all `/etc`, `/var`, `/usr`, `/srv`, and system variables (like `${APACHE_LOG_DIR}`) to your home directory equivalents.
  - Example replacements:
    - `/var/log/apache2` → `~/var/log/apache2`
    - `/var/run/apache2` → `~/var/run/apache2`
    - `/var/cache/apache2` → `~/var/cache/apache2`
    - `/etc/mime.types` → `~/etc/apache2/mime.types`
    - `/etc/apache2/magic` → `~/etc/apache2/magic`
  - Update `CacheRoot` to `~/var/cache/apache2` in all relevant files.

### Configure PATH Environment for CGI Scripts
Add PATH environment configuration to `~/etc/apache2/apache2.conf` to ensure CGI scripts can access your personal binaries and Rakudo:

```sh
# Add these lines to ~/etc/apache2/apache2.conf after the ServerName directive:
echo 'SetEnv PATH "'$HOME'/bin:/opt/rakudo/bin:/opt/rakudo/share/perl6/site/bin:/usr/local/bin:/usr/bin:/bin"' >> ~/etc/apache2/apache2.conf
echo 'PassEnv PATH' >> ~/etc/apache2/apache2.conf
```

## 5. Create Needed Directories
```sh
mkdir -p ~/var/log/apache2 ~/var/run/apache2 ~/var/cache/apache2 ~/web/default ~/web/test
```

### Configure DocumentRoot
For maximum flexibility, configure Apache's DocumentRoot to point to your home directory. This allows you to serve files from anywhere under your home directory:

```bash
# Update DocumentRoot in your main Apache configuration or virtual host
# Find your main vhost file (e.g., marvin.conf, 000-default.conf, etc.) and update it:
sed -i "s|DocumentRoot.*|DocumentRoot $HOME|" ~/etc/apache2/sites-enabled/your-vhost.conf

# Or update manually by editing the file and changing DocumentRoot to point to your home directory
# This allows URLs like https://yoursite.com/web/file.html to serve $HOME/web/file.html
```

**Note**: With DocumentRoot set to your home directory, your web content URLs will be:
- `~/web/default/index.html` → `https://yoursite.com/web/default/index.html`
- `~/web/test/color-test.cgi` → `https://yoursite.com/web/test/color-test.cgi`
- Any file at `~/public/file.html` → `https://yoursite.com/public/file.html`

This flexible setup allows you to:
- Keep your existing `~/web/default/` directory unchanged
- Use `~/web/test/` for testing scripts and examples
- Serve files from any subdirectory under your home directory
- Easily organize content without complex vhost configurations

## 6. Fix Permissions
- Ensure all directories and files are owned and writable by your user:
  ```sh
  chown -R $USER:$USER ~/var ~/etc/apache2 ~/web
  chmod -R u+rwX ~/var ~/etc/apache2 ~/web
  ```

## 7. Configure Cache Clean-up Daemon (htcacheclean)
- Create `~/.config/systemd/user/htcacheclean.service`:
  ```ini
  [Unit]
  Description=User Apache htcacheclean

  [Service]
  Type=simple
  ExecStart=/usr/bin/htcacheclean -d120 -D -p /home/youruser/var/cache/apache2 -l 300M
  Restart=on-failure

  [Install]
  WantedBy=default.target
  ```
- Enable and start the service:
  ```sh
  systemctl --user daemon-reload
  systemctl --user enable --now htcacheclean.service
  ```

## 8. Configure Automatic Startup with Systemd

To enable your userland Apache to start automatically at boot:

```sh
# Create the user systemd directory
mkdir -p ~/.config/systemd/user ~/var/lock/apache2

# Copy the Apache service file
cp ~/src/userland-apache/apache2.service.example ~/.config/systemd/user/apache2.service

# Add PATH environment to the service file for CGI script access
sed -i '/Environment=APACHE_LOG_DIR/a Environment=PATH=%h/bin:/opt/rakudo/bin:/opt/rakudo/share/perl6/site/bin:/usr/local/bin:/usr/bin:/bin' ~/.config/systemd/user/apache2.service

# Enable user lingering (allows user services to start at boot without login)
sudo loginctl enable-linger $(whoami)

# Reload systemd user daemon and enable the service
systemctl --user daemon-reload
systemctl --user enable apache2.service

# Start Apache via systemd (optional - it will start automatically at next boot)
systemctl --user start apache2.service

# Check service status
systemctl --user status apache2.service
```

### Systemd Service Management

Once configured, you can manage Apache using these systemd commands:

```sh
# Start Apache
systemctl --user start apache2.service

# Stop Apache  
systemctl --user stop apache2.service

# Restart Apache
systemctl --user restart apache2.service

# Reload Apache configuration
systemctl --user reload apache2.service

# Check status
systemctl --user status apache2.service

# View logs
journalctl --user -u apache2.service -f
```

## 9. Manual Start Apache in User Mode (Alternative)
If you prefer manual management instead of systemd:

```sh
  # Always use the full path to your config:
~/opt/apache2/bin/apachectl -f ~/etc/apache2/apache2.conf -k start
```

**Note**: With systemd enabled (recommended), Apache will start automatically at boot. Manual management is only needed if you disable the systemd service.

## 10. Testing Your Installation

After starting Apache, test that it's working correctly:

```bash
# Check if Apache is running
ps aux | grep apache2

# Test the web server response (HTTPS on port 8443)
curl -k -I https://localhost:8443

# Check the Apache version
~/opt/apache2/bin/httpd -v

# Validate configuration
~/opt/apache2/bin/httpd -t -f ~/etc/apache2/apache2.conf

# Check loaded modules
~/opt/apache2/bin/httpd -M
```

You should see:
- Apache processes running under your user account
- HTTP response with "Server: Apache/2.4.65 (Unix)" header
- Configuration validation showing "Syntax OK"

### Enable CGI Support

To test colored log output from CGI scripts, ensure the CGI module is enabled:

```bash
# Enable CGI module
ln -sf ../mods-available/cgid.load ~/etc/apache2/mods-enabled/cgid.load
ln -sf ../mods-available/cgid.conf ~/etc/apache2/mods-enabled/cgid.conf

# Restart Apache to load the module
~/opt/apache2/bin/httpd -f ~/etc/apache2/apache2.conf -k graceful

# Verify CGI module is loaded
~/opt/apache2/bin/httpd -M | grep cgi
```

### Environment Variables for CGI

CGI scripts can be executed through two methods:

**Method 1: Using mod_cgid (recommended for most cases)**
```bash
# Enable CGI module
ln -sf ../mods-available/cgid.load ~/etc/apache2/mods-enabled/cgid.load
ln -sf ../mods-available/cgid.conf ~/etc/apache2/mods-enabled/cgid.conf

# Add environment variables to ~/etc/apache2/apache2.conf after ServerName:
SetEnv PATH "/home/yourusername/bin:/opt/rakudo/bin:/opt/rakudo/share/perl6/site/bin:/usr/local/bin:/usr/bin:/bin"

# Restart Apache
~/opt/apache2/bin/httpd -f ~/etc/apache2/apache2.conf -k graceful
```

**Method 2: Using AddHandler with PassEnv (if your vhost already uses this)**
If your vhost configuration uses `AddHandler cgi-script .cgi` with `PassEnv PATH`, then CGI scripts inherit the Apache process's environment. Start Apache with the proper PATH:

```bash
# Stop Apache first
~/opt/apache2/bin/httpd -f ~/etc/apache2/apache2.conf -k stop

# Start Apache with extended PATH
PATH="$HOME/bin:/opt/rakudo/bin:/opt/rakudo/share/perl6/site/bin:$PATH" \
  ~/opt/apache2/bin/httpd -f ~/etc/apache2/apache2.conf -D FOREGROUND &
```

**Note**: Method 2 is what's currently working because your vhost configuration includes `PassEnv PATH` and `AddHandler cgi-script .cgi`, which allows CGI execution without mod_cgid by using the Apache process's own environment.

### SSL Configuration

To set up SSL for secure HTTPS connections on port 8443 (since userland Apache cannot bind to privileged port 443):

```bash
# Enable SSL module
ln -sf ../mods-available/ssl.load ~/etc/apache2/mods-enabled/ssl.load
ln -sf ../mods-available/ssl.conf ~/etc/apache2/mods-enabled/ssl.conf
ln -sf ../mods-available/socache_shmcb.load ~/etc/apache2/mods-enabled/socache_shmcb.load

# Create SSL directories
mkdir -p ~/etc/apache2/ssl/certs ~/etc/apache2/ssl/private
chmod 700 ~/etc/apache2/ssl/private

# Move your certificate and key files
mv ~/your-domain.crt ~/etc/apache2/ssl/certs/
mv ~/your-domain.key ~/etc/apache2/ssl/private/
chmod 600 ~/etc/apache2/ssl/private/your-domain.key

# Add SSL port to ~/etc/apache2/ports.conf (remove HTTP port for security)
# Note: Using port 8443 instead of 443 because userland Apache cannot bind to privileged ports (<1024)
sed -i '/^Listen 8080$/d' ~/etc/apache2/ports.conf
echo "Listen 8443" >> ~/etc/apache2/ports.conf

# Convert your HTTP vhost to HTTPS by changing the VirtualHost directive:
<VirtualHost *:8443>
  # SSL Configuration
  SSLEngine on
  SSLCertificateFile /home/yourusername/etc/apache2/ssl/certs/your-domain.crt
  SSLCertificateKeyFile /home/yourusername/etc/apache2/ssl/private/your-domain.key
  SSLProtocol all -SSLv2 -SSLv3
  SSLCipherSuite ECDHE+AESGCM:ECDHE+AES256:ECDHE+AES128:!aNULL:!MD5:!DSS
  
  ServerName your-domain.com
  # ... rest of your vhost configuration
</VirtualHost>

# Fix SSL configuration issues
sed -i '/SSLPassPhraseDialog/s/^/#/' ~/etc/apache2/mods-enabled/ssl.conf

# Test and reload
~/opt/apache2/bin/httpd -f ~/etc/apache2/apache2.conf -t
~/opt/apache2/bin/httpd -f ~/etc/apache2/apache2.conf -k graceful

# Verify SSL is working
curl -k -I https://your-domain.com:8443/
```

### Testing Colored Log Output

To test if your CGI scripts can write colored messages to Apache error logs:

```bash
# Create a simple test CGI script
cat > ~/web/test/color-test.cgi << 'EOF'
#!/bin/bash
echo "Content-Type: text/html"
echo ""
echo "<h1>Color Test</h1>"

# Write colored messages to stderr (Apache error log)
echo -e "\033[31m[DEBUG]\033[0m Red debug message" >&2
echo -e "\033[33m[INFO]\033[0m Yellow info message" >&2
echo -e "\033[32m[SUCCESS]\033[0m Green success message" >&2

echo "<p>Check error logs for colored output</p>"
EOF

chmod +x ~/web/test/color-test.cgi

# Execute the test
curl -k https://localhost:8443/web/test/color-test.cgi

# Check if color codes are preserved (they appear as \x1b sequences)
tail ~/var/log/apache2/error.log | grep "\\x1b"

# View logs with actual colors using sed conversion
tail -f ~/var/log/apache2/error.log | sed 's/\\x1b/\x1b/g'
```

**Note**: With the colored log patch applied to Apache 2.4.65, CGI scripts can now write raw ANSI escape sequences directly to the error log without escaping. This means colored output from CGI stderr will display properly when viewing logs with `less -R` or `tail -f | cat`.

### Testing PATH Access in CGI Scripts

To verify that your CGI scripts can access executables in `$HOME/bin` and `/opt/rakudo/bin`:

```bash
# Create a simple PATH test script
cat > ~/web/test/path-test.cgi << 'EOF'
#!/bin/bash
echo "Content-Type: text/plain"
echo ""
echo "PATH Environment Test"
echo "===================="
echo "PATH: $PATH"
echo ""
echo "Available executables:"
echo "- which: $(which which 2>/dev/null || echo 'not found')"
echo "- perl6: $(which perl6 2>/dev/null || echo 'not found')"  
echo "- raku: $(which raku 2>/dev/null || echo 'not found')"
echo ""
echo "Home bin directory contents:"
ls -la $HOME/bin/ 2>/dev/null || echo "Directory not found or empty"
EOF

chmod +x ~/web/test/path-test.cgi

# Test the script
curl -k https://localhost:8443/web/test/path-test.cgi
```

### Testing Scripts

This guide includes test scripts to verify your installation:

```bash
# 1. Comprehensive installation test (21 tests)
~/src/userland-apache/test-apache-installation.sh

# 2. Colored log preservation test (interactive)
~/src/userland-apache/test-colored-logs.sh

# 3. Test CGI scripts (copy to your web directory first):
# - path-test.cgi: Tests PATH environment access
# - color-test.cgi: Tests colored stderr output

# Copy test CGI scripts to web directory:
cp ~/src/userland-apache/path-test.cgi ~/web/test/
cp ~/src/userland-apache/color-test.cgi ~/web/test/
chmod +x ~/web/test/*.cgi
```

### Quick Test Access

With DocumentRoot set to your home directory, you can quickly test your setup:

```bash
# Test the web interface
curl -k https://localhost:8443/web/test/

# Test PATH environment in CGI
curl -k https://localhost:8443/web/test/path-test.cgi

# Test colored log output  
curl -k https://localhost:8443/web/test/color-test.cgi

# Then check the logs for colored output:
tail -10 ~/var/log/apache2/error.log | grep "\\x1b"
```

## 11. (Optional) SSH Port Forwarding
- To access your user Apache remotely:
  ```sh
  ssh -L localport:localhost:apacheport remotehost
  ```

---

## Summary

This guide provides a complete process for building and installing Apache HTTP Server from source in user space. The process includes:

1. **Building from Source**: Download, verify, configure, and compile Apache 2.4.65 with comprehensive module support
2. **User Space Installation**: Install Apache to user directories (`~/opt/apache2`, `~/etc/apache2`, `~/var/`)
3. **Configuration Management**: Update module paths, resolve MPM conflicts, and create missing essential modules
4. **Automatic Startup**: Configure systemd user services for Apache and cache cleanup with boot-time startup
5. **Testing and Validation**: Verify the installation is working correctly

This approach provides a fully user-space, system-independent Apache deployment that doesn't require root privileges and won't conflict with system Apache installations.
