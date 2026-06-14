# networking resources
resource "aws_vpc" "public_vpc" {
  cidr_block = "10.0.0.0/16"
  tags = {
    Name = "my-public-vpc01"
  }
}

resource "aws_subnet" "public-subnet-A" {
  availability_zone = "us-east-1a"
  cidr_block        = "10.0.0.0/22"
  vpc_id            = aws_vpc.public_vpc.id
  tags = {
    Name = "public-subnet-1-A"
  }
}

resource "aws_subnet" "public-subnet-B" {
  availability_zone = "us-east-1b"
  cidr_block        = "10.0.4.0/22"
  vpc_id            = aws_vpc.public_vpc.id
  tags = {
    Name = "public-subnet-1-B"
  }
}

resource "aws_subnet" "private-subnet-A" {
  availability_zone = "us-east-1a"
  cidr_block        = "10.0.8.0/23"
  vpc_id            = aws_vpc.public_vpc.id
  tags = {
    Name = "private-subnet-1-A"
  }
}

resource "aws_subnet" "private-subnet-B" {
  availability_zone = "us-east-1b"
  cidr_block        = "10.0.10.0/23"
  vpc_id            = aws_vpc.public_vpc.id
  tags = {
    Name = "private-subnet-1-B"
  }
}


# load balancers
resource "aws_security_group" "alb-sg" {
  vpc_id = aws_vpc.public_vpc.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "web-sg" {
  vpc_id = aws_vpc.public_vpc.id

  ingress {
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.alb-sg.id]
  }

  ingress {
    from_port       = 443
    to_port         = 443
    protocol        = "tcp"
    security_groups = [aws_security_group.alb-sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "app-sg" {
  vpc_id = aws_vpc.public_vpc.id


ingress { 
  from_port = 8080
  to_port = 8080
  protocol = "tcp"
  security_groups = [aws_security_group.web-sg.id]

}

egress {
  from_port = 0
  to_port = 0
  protocol = "-1"
  cidr_blocks = ["0.0.0.0/0"]

}

}

resource "aws_security_group" "db-sg" {
  vpc_id = aws_vpc.public_vpc.id
  ingress {
from_port = 3306
to_port = 3306
protocol = "tcp"
security_groups = [aws_security_group.app-sg.id]
  }

egress {
from_port = 0
to_port = 0
protocol = "-1"
cidr_blocks = ["0.0.0.0/0"]


}
}

resource "aws_internet_gateway" "IGW" {
  vpc_id = aws_vpc.public_vpc.id
  tags = {
name= "internet gateway"
  }
  
}

resource "aws_route_table" "Public-route-table" {
  vpc_id = aws_vpc.public_vpc.id
  
  route{ 
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.IGW.id
    

  }
}
resource "aws_route_table_association" "Public-route-table-association-A" {
  subnet_id      = aws_subnet.public-subnet-A.id
  route_table_id = aws_route_table.Public-route-table.id
}

resource "aws_route_table_association" "Public-route-table-association-B" {
  subnet_id      = aws_subnet.public-subnet-B.id
  route_table_id = aws_route_table.Public-route-table.id
}

resource "aws_route_table_association" "Private-route-table-association-A" {
  subnet_id      = aws_subnet.private-subnet-A.id
  route_table_id = aws_route_table.private-route-table.id
}

resource "aws_route_table_association" "Private-route-table-association-B" {
  subnet_id      = aws_subnet.private-subnet-B.id
  route_table_id = aws_route_table.private-route-table.id
}


resource "aws_nat_gateway" "Nat-Gateway" {
  allocation_id = aws_eip.nat-eip.id
  subnet_id = aws_subnet.public-subnet-A.id
  
}

resource "aws_eip" "nat-eip" {
  domain = "vpc"
}

resource "aws_route_table" "private-route-table" {
  vpc_id = aws_vpc.public_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.Nat-Gateway.id
  }
  
}


resource "aws_alb" "Three-tier-alb" {
  load_balancer_type = "application"
  security_groups = [aws_security_group.alb-sg.id]
  subnets = [
    aws_subnet.public-subnet-A.id,
    aws_subnet.public-subnet-B.id,
  ]
  internal = false
}

resource "aws_lb_target_group" "alb-target-group" {
  name = "alb-target-group"
  port = 80
  protocol = "HTTP"
  vpc_id = aws_vpc.public_vpc.id
  health_check {
    path = "/"
    protocol = "HTTP"
  }
}

resource "aws_alb_listener" "http" {
  load_balancer_arn = aws_alb.Three-tier-alb.arn
  port = 80
  protocol = "HTTP"

  default_action {
    type = "forward"
    target_group_arn = aws_lb_target_group.alb-target-group.arn
  }
}

resource "aws_lb_target_group_attachment" "web1" {
  target_group_arn = aws_lb_target_group.alb-target-group.arn
  target_id = aws_instance.web-ec2.id
  port = 80
}

resource "aws_lb_target_group_attachment" "app" {
  target_group_arn = aws_lb_target_group.alb-target-group.arn
  target_id = aws_instance.app-ec2.id
  port = 80 
}



resource "aws_instance" "web-ec2" {
  instance_type          = "t3.micro"
  ami                    = "ami-0521cb2d60cfbb1a6"
  key_name = "Aws-AD-LAB"
  vpc_security_group_ids = [aws_security_group.web-sg.id]
  subnet_id              = aws_subnet.public-subnet-A.id
}

resource "aws_instance" "app-ec2" {
  instance_type          = "t3.micro"
  ami                    = "ami-0521cb2d60cfbb1a6"
  vpc_security_group_ids = [aws_security_group.app-sg.id]
  subnet_id              = aws_subnet.private-subnet-A.id
}

resource "aws_db_subnet_group" "rds-subnet-group" {
  name       = "rds-subnet-group"
  subnet_ids = [
    aws_subnet.private-subnet-A.id,
    aws_subnet.private-subnet-B.id,
  ]
}

resource "aws_db_instance" "rds-db-instance" {
  allocated_storage    = 10
  db_name              = "rdsdbinstance"
  engine               = "mysql"
  instance_class       = "db.t3.micro"
  username             = "rjnoord"
  password             = "Ilovemymom11?"
  db_subnet_group_name = aws_db_subnet_group.rds-subnet-group.name
  vpc_security_group_ids = [aws_security_group.db-sg.id]
  skip_final_snapshot  = true
}