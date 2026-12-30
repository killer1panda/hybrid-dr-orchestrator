# ==============================================================================
# Puppet Manifest: PostgreSQL 16 Client & Restore Automation
# Student: Saharsh Kumar (SAP ID: 500119028)
# ==============================================================================

class hybrid_dr::postgres_client {

  file { '/opt/hybrid-dr/scripts/restore_wal.sh':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0750',
    content => @(EOF)
      #!/usr/bin/env bash
      # Managed by Puppet: S3 Encrypted WAL Replay Script
      set -euo pipefail
      BUCKET="hybrid-dr-backups-758579869433-ap-southeast-2"
      WAL_DEST="/opt/hybrid-dr/wal_archive"
      echo "[Puppet-Job] Syncing latest encrypted WAL segments from S3..."
      aws s3 sync "s3://${BUCKET}/wal/" "${WAL_DEST}/" --only-show-errors
      echo "[Puppet-Job] S3 WAL synchronization complete."
      | EOF
  }

  cron { 'sync_dr_wal_segments':
    command => '/opt/hybrid-dr/scripts/restore_wal.sh > /var/log/wal_sync.log 2>&1',
    user    => 'root',
    minute  => '*/5',
    require => File['/opt/hybrid-dr/scripts/restore_wal.sh'],
  }
}
