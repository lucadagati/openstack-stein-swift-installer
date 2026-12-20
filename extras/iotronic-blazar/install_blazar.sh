apt -y install git

git clone https://opendev.org/openstack/blazar
git clone https://opendev.org/openstack/blazar-nova
git clone https://opendev.org/openstack/python-blazarclient

python ./blazar/setup.py install
python ./blazar-nova/setup.py install
python ./python-blazarclient/setup.py install

mkdir /etc/blazar
cd /etc/blazar
tox -e genconfig
mv etc/blazar/blazar.conf.sample /etc/blazar/blazar.conf
