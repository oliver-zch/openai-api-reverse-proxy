-- body_filter.lua: 处理响应体，提取 usage 信息
local cjson = require "cjson.safe"

local ctx = ngx.ctx
local chunk = ngx.arg[1]
local eof = ngx.arg[2]

-- 初始化上下文
if ctx.response_buffer == nil then
    ctx.response_buffer = ""
    ctx.prompt_tokens = 0
    ctx.completion_tokens = 0
end

-- 累积响应数据
if chunk and chunk ~= "" then
    ctx.response_buffer = ctx.response_buffer .. chunk
end

-- 只在响应完成时解析
if not eof then
    return
end

local response_data = ctx.response_buffer

if not response_data or response_data == "" then
    return
end

-- 判断是否为流式响应（检查是否包含 SSE 格式）
local is_sse = response_data:find("^data:") ~= nil or response_data:find("\ndata:") ~= nil

if is_sse then
    -- 流式响应：解析 SSE 格式
    -- vLLM 的 stream_options.include_usage=true 会在最后一个有效消息中返回 usage
    -- 格式: data: {"id":"...","usage":{...}}\n\n
    for line in response_data:gmatch("data: ([^\n]+)") do
        if line ~= "[DONE]" then
            local data, err = cjson.decode(line)
            if data and data.usage then
                ctx.prompt_tokens = data.usage.prompt_tokens or 0
                ctx.completion_tokens = data.usage.completion_tokens or 0
                -- 找到 usage 后可以继续解析，以防有多个 usage 块
            end
        end
    end
else
    -- 非流式响应：直接解析 JSON
    local data, err = cjson.decode(response_data)
    if data then
        if data.usage then
            ctx.prompt_tokens = data.usage.prompt_tokens or 0
            ctx.completion_tokens = data.usage.completion_tokens or 0
        end
    else
        ngx.log(ngx.WARN, "Failed to parse response JSON: ", err)
    end
end
