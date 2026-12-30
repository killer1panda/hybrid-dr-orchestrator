# ==============================================================================
# Puppet Manifest: WireGuard Hybrid Transport Tunnel Configuration
# Student: Saharsh Kumar (SAP ID: 500119028)
# ==============================================================================

class hybrid_dr::wireguard {

  file { '/etc/wireguard':
    ensure => directory,
    owner  => 'root',
    group  => 'root',
    mode   => '0700',
  }

  file { '/etc/wireguard/wg0.conf':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0600',
    content => @(EOF)
      # Managed by Puppet: WireGuard Interface Configuration
      [Interface]
      Address = 10.99.0.1/24
      ListenPort = 51820
      PrivateKey = REPLACE_WITH_SECURE_VAULT_PRIVATE_KEY

      [Peer]
      # On-premises Private Lab Gateway
      PublicKey = REPLACE_WITH_ONPREM_PUBLIC_KEY
      AllowedIPs = 10.99.0.2/32, 192.168.10.0/24
      PersistentKeepalive = 25
      | EOF
  }

  service { 'wg-quick@wg0':
    ensure    => running,
    enable    => true,
    require   => File['/etc/wireguard/wg0.conf'],
    subscribe => File['/etc/wireguard/wg0.conf'],
  }
}
