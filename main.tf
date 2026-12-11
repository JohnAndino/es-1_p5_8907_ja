provider "aws" {
  region = "us-east-1"
}

//grupo de seguridad para ec2

resource "aws_security_group" "ja-security-group-ec2" {
  name        = "ja_security_group_ec2"
  description = "grupo de seguridad para ec2"
  vpc_id      = "vpc-0122b2d4ff694cb1f"
}

//grupo de seguridad para elb

resource "aws_security_group" "ja-security-group-elb" {
  name        = "ja-security-group-elb"
  description = "grupo de seguridad para elb"
  vpc_id      = "vpc-0122b2d4ff694cb1f"
}

//Reglas para ec2
//Regla de entrada http

resource "aws_vpc_security_group_ingress_rule" "ingress-http-ec2" {
  security_group_id = aws_security_group.ja-security-group-ec2.id
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  #Destino
  referenced_security_group_id = aws_security_group.ja-security-group-elb.id
}

//Regla de salida alltrafic
resource "aws_vpc_security_group_egress_rule" "egress-alltrafic-ec2" {
  security_group_id = aws_security_group.ja-security-group-ec2.id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

//Reglas para elb
//Regla de entrada http
resource "aws_vpc_security_group_ingress_rule" "ingress-http-elb" {
  security_group_id = aws_security_group.ja-security-group-elb.id
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = "0.0.0.0/0"
}

//Regla de salida http
resource "aws_vpc_security_group_egress_rule" "egress-http-elb" {
  security_group_id = aws_security_group.ja-security-group-elb.id
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  #Destino
  referenced_security_group_id = aws_security_group.ja-security-group-ec2.id
}

//creacion de las 3 instancias ec2
resource "aws_instance" "ja-instancias-ec2" {
  ami                    = "ami-00be561c77abfcb70"
  instance_type          = "t2.micro"
  key_name               = "mi-primera-llaves-ja"
  count                  = 3
  vpc_security_group_ids = [aws_security_group.ja-security-group-ec2.id]
  user_data              = <<-USERDATA
  #!/bin/bash
  dnf update -y
  dnf install -y httpd
  systemctl enable --now httpd
  //copiar archivos de git
  dnf install -y git 
  cp -r ORIGEN/. DESTINO/
  echo "CONTENIDO" > /ruta/archivo.html 
  git clone https://github.com/edison-89/app-web-cloud.git/tmp/aplicacion 
  HOSTNAME=$(hostname)
  sed -i "s/HOSTNAME/$(hostname)/g" /var/www/html/index.html
  USERDATA

  tags = {
    "name" = "ja-instancias-ec2-${count.index + 1}"
  }
}

// Creacion del ALB
resource "aws_lb" "ja-alb" {
  name               = "ja-alb"
  internal           = false
  load_balancer_type = "application"
  ip_address_type    = "ipv4"
  security_groups    = [aws_security_group.ja-security-group-elb.id]
  subnets = ["subnet-06ce8074f1e72fe67",
    "subnet-077c4e9a5b8544510",

    "subnet-02e5e719acc014655",

    "subnet-0e47ce82f4787607d",

    "subnet-00006be4327e15eb3",

  "subnet-074e563e357ccf469"]
  tags = {
    Name = "ja-alb"
  }

}

//creacion del target group
resource "aws_lb_target_group" "ja-target-group" {
  name                          = "ja-target-group"
  port                          = 80
  protocol                      = "HTTP"
  protocol_version              = "HTTP1"
  target_type                   = "instance"
  vpc_id                        = "vpc-0122b2d4ff694cb1f"
  load_balancing_algorithm_type = "round_robin"
  health_check {
    enabled             = true
    protocol            = "HTTP"
    port                = 80
    path                = "/"
    interval            = 30
    timeout             = 5
    unhealthy_threshold = 2
    healthy_threshold   = 2
    matcher             = "200"
  }

  tags = {
    Name = "ja-target-group"
  }
}

//creacion del listener 
//asociacion de las intancias ec2 al target group
resource "aws_lb_target_group_attachment" "ja-target-group-asociado" {
  count            = 3
  target_group_arn = aws_lb_target_group.ja-target-group.arn
  target_id        = aws_instance.ja-instancias-ec2[count.index].id
  port             = 80
}

//creacion del listener del ALB
resource "aws_lb_listener" "ja-listener" {
  load_balancer_arn = aws_lb.ja-alb.arn
  port              = 80
  protocol          = "HTTP"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.ja-target-group.arn
  }
}




