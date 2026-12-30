#
# Cookbook:: hybrid_dr
# Recipe:: default
# Student: Saharsh Kumar (SAP ID: 500119028)
#

# Install prerequisite OS packages
apt_update 'update_apt_cache' do
  action :periodic
end

package %w(curl jq unzip wireguard-tools nginx) do
  action :install
end

# Create system directories
directory '/opt/hybrid-dr' do
  owner 'root'
  group 'root'
  mode '0750'
  action :create
end

directory '/opt/hybrid-dr/wal_archive' do
  owner 'root'
  group 'root'
  mode '0750'
  action :create
end

# Include component recipes
include_recipe 'hybrid_dr::web'
include_recipe 'hybrid_dr::database'
