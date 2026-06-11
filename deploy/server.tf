data "yandex_compute_image" "ubuntu" {
  family = "ubuntu-2204-lts"
}

resource "yandex_compute_instance" "zomboid" {
  name = "zomboid"

  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      size     = 30
    }
  }

  resources {
    cores  = 4
    memory = 8
  }

  network_interface {
    subnet_id = yandex_vpc_subnet.subnet-1.id
    nat       = true
  }

  metadata = {
    user-data = templatefile("${path.module}/cloud-config.yml", {
      admin_password         = var.admin_password
      workshop_collection_id = var.workshop_collection_id
      pz_install_mods_script = file("${path.module}/pz-install-mods.sh")
    })
  }

  secondary_disk {
    disk_id     = yandex_compute_disk.datadisk.id
    device_name = "datadisk"
  }
}
