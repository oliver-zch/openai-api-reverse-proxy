-- log.lua: 将 token 使用量写入 CSV 日志文件
local ctx = ngx.ctx

local api_key = ctx.api_key or "-"
local prompt_tokens = ctx.prompt_tokens or 0
local completion_tokens = ctx.completion_tokens or 0

-- 只记录有效的 token 使用（至少有一个不为0）
if prompt_tokens == 0 and completion_tokens == 0 then
    return
end

-- 获取当前时间（ISO 8601 格式）
local timestamp = ngx.localtime()

-- 处理 api_key 中可能存在的逗号（CSV 安全）
if api_key:find(",") then
    api_key = '"' .. api_key:gsub('"', '""') .. '"'
end

-- CSV 格式：时间,key,输入token,输出token
local log_line = string.format("%s,%s,%d,%d\n",
    timestamp,
    api_key,
    prompt_tokens,
    completion_tokens
)

-- 日志文件路径
local log_file = ngx.var.token_log_file or "/usr/local/openresty/nginx/logs/token_usage.csv"

-- 写入日志文件
local file, err = io.open(log_file, "a")
if file then
    file:write(log_line)
    file:close()
else
    ngx.log(ngx.ERR, "Failed to open token log file: ", err)
end
