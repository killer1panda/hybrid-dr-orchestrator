# ==============================================================================
# Puppet Master Site Manifest: Hybrid Cloud Disaster Recovery Nodes
# Student: Saharsh Kumar (SAP ID: 500119028)
# Institution: UPES Dehradun
# ==============================================================================

node default {
  include hybrid_dr
}

node 'onprem-node.dr-lab.internal' {
  class { 'hybrid_dr':
    role            => 'primary',
    wireguard_ip    => '10.99.0.2/24',
    enable_rpo_probe=> true,
  }
}

node 'aws-replica.dr-lab.internal' {
  class { 'hybrid_dr':
    role            => 'replica',
    wireguard_ip    => '10.99.0.1/24',
    enable_rpo_probe=> false,
  }
}
