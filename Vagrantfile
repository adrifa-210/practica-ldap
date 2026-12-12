# Vagrantfile
Vagrant.configure("2") do |config|
  config.vm.box = "debian/bookworm64"
  config.vm.synced_folder ".", "/vagrant", disabled: true

  config.vm.provision "shell", inline: "rm -rf /vagrant/files && mkdir -p /vagrant && chown vagrant:vagrant /vagrant"
  config.vm.provision "file", source: "files", destination: "/vagrant/files"

  config.vm.define "dns" do |m|
    m.vm.hostname = "dns.adrian.test"
    m.vm.network "private_network", ip: "192.168.57.5"
    m.vm.provision "shell", path: "provision/dns.sh"
  end

  config.vm.define "negocio" do |m|
    m.vm.hostname = "negocio.adrian.test"
    m.vm.network "private_network", ip: "192.168.57.7"
    m.vm.provision "shell", path: "provision/negocio.sh"
  end

  config.vm.define "ldap" do |m|
    m.vm.hostname = "ldap.adrian.test"
    m.vm.network "private_network", ip: "192.168.57.8"
    m.vm.provision "shell", path: "provision/ldap.sh"
  end
end