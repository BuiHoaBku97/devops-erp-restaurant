# Sử dụng base image Debian chính thức hỗ trợ jemalloc tối ưu bộ nhớ
FROM fluent/fluentd:v1.19.3-debian-2.2
 
USER root
# Cài đặt plugin output Elasticsearch và chuẩn bị thư mục buffer
RUN gem install fluent-plugin-elasticsearch -v8.15.0 --no-document \
    && mkdir -p /fluentd/buffer \
    && chown -R fluent:fluent /fluentd
USER fluent