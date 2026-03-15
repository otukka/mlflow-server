FROM ubuntu:22.04

RUN apt update -y && apt install -y \
    libjemalloc-dev \
    libboost-dev \
    libboost-filesystem-dev \
    libboost-system-dev \
    libboost-regex-dev \
    musl-dev \
    g++  \
    cmake \
    make  \
    bash  \
    curl  \
    gcc \
    tar  \
    wget \
    git \
    flex \
    bison \
    autoconf \
    python3.11 \
    python3-pip \
    sqlite3 


RUN pip3 install --upgrade pip setuptools

# RUN pip3 install mlflow==2.9.2
RUN pip3 install mlflow

RUN useradd -r mlflow 

RUN mkdir -p /out/mlruns 

RUN chown -R mlflow:mlflow /out

USER mlflow

WORKDIR /out