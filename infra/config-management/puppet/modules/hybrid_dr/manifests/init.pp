# ==============================================================================
# Puppet Module: hybrid_dr
# Student: Saharsh Kumar (SAP ID: 500119028)
# Purpose: Installs, configures, and enforces desired state for hybrid DR infrastructure.
# ==============================================================================

class hybrid_dr (
  String $role             = 'replica',
  String $wireguard_ip     = '10.99.0.1/24',
  Boolean $enable_rpo_probe= false,
  String $s3_backup_bucket = 'hybrid-dr-backups-758579869433-ap-southeast-2',
) {

  # Base package dependencies
  package { ['curl', 'jq', 'unzip', 'wireguard-tools', 'postgresql-client-16', 'nginx']:
    ensure => installed,
  }

  # Include component manifests
  include hybrid_dr::nginx
  include hybrid_dr::postgres_client
  include hybrid_dr::wireguard

  if $enable_rpo_probe {
    include hybrid_dr::probe
  }

  # Ensure DR state directories exist
  file { ['/opt/hybrid-dr', '/opt/hybrid-dr/backups', '/opt/hybrid-dr/wal_archive']:
    ensure => directory,
    owner  => 'root',
    group  => 'root',
    mode   => '0750',
  }
}
