#
# Cookbook:: hybrid_dr
# Recipe:: web
# Student: Saharsh Kumar (SAP ID: 500119028)
#

template '/etc/nginx/sites-available/hybrid_dr.conf' do
  source 'nginx_site.conf.erb'
  mode '0644'
  owner 'root'
  group 'root'
  variables(
    listen_port: node['hybrid_dr']['web']['listen_port'],
    backend_url: node['hybrid_dr']['web']['app_backend']
  )
  notifies :restart, 'service[nginx]', :delayed
end

link '/etc/nginx/sites-enabled/hybrid_dr.conf' do
  to '/etc/nginx/sites-available/hybrid_dr.conf'
  notifies :restart, 'service[nginx]', :delayed
end

service 'nginx' do
  action [:enable, :start]
end
