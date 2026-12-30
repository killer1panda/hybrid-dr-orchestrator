# ==============================================================================
# Puppet Manifest: Nginx Reverse Proxy Configuration & Ingress
# Student: Saharsh Kumar (SAP ID: 500119028)
# ==============================================================================

class hybrid_dr::nginx {

  service { 'nginx':
    ensure     => running,
    enable     => true,
    hasrestart => true,
    require    => Package['nginx'],
  }

  file { '/etc/nginx/sites-available/hybrid_dr.conf':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => @(EOF)
      # Managed by Puppet: Hybrid Cloud DR Reverse Proxy Ingress
      server {
          listen 8080 default_server;
          server_name app.dr-lab.internal;

          location /healthz {
              access_log off;
              return 200 '{"status":"healthy","host":"dr-replica","timestamp_utc":"$time_iso8601","managed_by":"puppet"}\n';
              add_header Content-Type application/json;
          }

          location / {
              proxy_pass http://127.0.0.1:8000;
              proxy_set_header Host $host;
              proxy_set_header X-Real-IP $remote_addr;
              proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
              proxy_connect_timeout 5s;
              proxy_read_timeout 30s;
          }
      }
      | EOF
    notify  => Service['nginx'],
  }

  file { '/etc/nginx/sites-enabled/hybrid_dr.conf':
    ensure  => link,
    target  => '/etc/nginx/sites-available/hybrid_dr.conf',
    require => File['/etc/nginx/sites-available/hybrid_dr.conf'],
    notify  => Service['nginx'],
  }
}
