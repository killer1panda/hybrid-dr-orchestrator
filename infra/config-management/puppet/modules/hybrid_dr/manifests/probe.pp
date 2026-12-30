# ==============================================================================
# Puppet Manifest: Monotonic RPO Probe Daemon Systemd Service
# Student: Saharsh Kumar (SAP ID: 500119028)
# ==============================================================================

class hybrid_dr::probe {

  file { '/etc/systemd/system/rpo-probe.service':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => @(EOF)
      [Unit]
      Description=Continuous RPO Monotonic Probe Daemon (Hybrid DR)
      After=network.target postgresql.service

      [Service]
      Type=simple
      User=root
      WorkingDirectory=/opt/hybrid-dr
      ExecStart=/usr/bin/python3 /opt/hybrid-dr/scripts/rpo_probe.py
      Restart=always
      RestartSec=3

      [Install]
      WantedBy=multi-user.target
      | EOF
  }

  service { 'rpo-probe':
    ensure    => running,
    enable    => true,
    require   => File['/etc/systemd/system/rpo-probe.service'],
    subscribe => File['/etc/systemd/system/rpo-probe.service'],
  }
}
