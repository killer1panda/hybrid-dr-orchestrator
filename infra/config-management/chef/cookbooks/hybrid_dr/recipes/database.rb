#
# Cookbook:: hybrid_dr
# Recipe:: database
# Student: Saharsh Kumar (SAP ID: 500119028)
#

package 'postgresql-client-16' do
  action :install
end

file '/opt/hybrid-dr/scripts/s3_wal_fetch.sh' do
  content <<-EOF
    #!/bin/bash
    # Managed by Chef: S3 Continuous WAL Recovery Replay
    aws s3 sync s3://#{node['hybrid_dr']['s3_backup_bucket']}/wal/ /opt/hybrid-dr/wal_archive/ --only-show-errors
  EOF
  mode '0750'
  owner 'root'
  group 'root'
  action :create
end

cron 'chef_s3_wal_sync' do
  minute '*/5'
  command '/opt/hybrid-dr/scripts/s3_wal_fetch.sh > /dev/null 2>&1'
  user 'root'
  action :create
end
