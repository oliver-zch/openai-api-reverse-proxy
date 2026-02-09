-- access.lua: 处理请求，提取 API key，注入 stream_options
local cjson = require "cjson.safe"

-- 提取并处理 API key（去除 Bearer 前缀）
local auth_header = ngx.var.http_authorization or ""
local api_key = auth_header
if auth_header:sub(1, 7) == "Bearer " then
    api_key = auth_header:sub(8)
end
ngx.var.api_key = api_key ~= "" and api_key or "-"

-- 读取请求体
ngx.req.read_body()
local body = ngx.req.get_body_data()

if not body then
    return
end

local data, err = cjson.decode(body)
if not data then
    ngx.log(ngx.WARN, "Failed to parse request body: ", err)
    return
end

-- 检查是否为流式请求
local is_stream = data.stream == true

-- 存储流式标志到上下文
local ctx = ngx.ctx
ctx.is_stream = is_stream
ctx.api_key = ngx.var.api_key

if is_stream then
    -- 注入 stream_options 以获取 usage 信息
    if not data.stream_options then
        data.stream_options = {}
    end
    data.stream_options.include_usage = true

    -- 重新编码并设置请求体
    local new_body = cjson.encode(data)
    ngx.req.set_body_data(new_body)
    ngx.req.set_header("Content-Length", #new_body)
end

-- 初始化响应缓冲区
ctx.response_buffer = ""
ctx.prompt_tokens = 0
ctx.completion_tokens = 0
