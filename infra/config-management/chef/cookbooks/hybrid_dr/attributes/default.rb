# Default attributes for hybrid_dr cookbook
default['hybrid_dr']['environment'] = 'production-dr'
default['hybrid_dr']['author'] = 'Saharsh Kumar (SAP ID: 500119028)'
default['hybrid_dr']['web']['listen_port'] = 8080
default['hybrid_dr']['web']['app_backend'] = 'http://127.0.0.1:8000'
default['hybrid_dr']['s3_backup_bucket'] = 'hybrid-dr-backups-758579869433-ap-southeast-2'
default['hybrid_dr']['wireguard']['ip'] = '10.99.0.1/24'
default['hybrid_dr']['wireguard']['listen_port'] = 51820
default['hybrid_dr']['postgres']['version'] = '16'
