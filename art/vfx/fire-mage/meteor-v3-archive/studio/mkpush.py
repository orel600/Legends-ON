import json
import os; os.chdir(os.path.dirname(os.path.abspath(__file__)))
s=open('Meteor5.luau',encoding='utf-8').read(); cli=open('Meteor5Client.client.luau',encoding='utf-8').read()
lua='''local RS=game:GetService("ReplicatedStorage")
local m=RS:FindFirstChild("Meteor5") or Instance.new("ModuleScript")
m.Name="Meteor5"; m.Source=%s; m.Parent=RS
local SPS=game.StarterPlayer.StarterPlayerScripts
local c=SPS:FindFirstChild("Meteor5Client") or Instance.new("LocalScript")
c.Name="Meteor5Client"; c.Source=%s; c.Parent=SPS
return "pushed "..#m.Source
''' % (json.dumps(s), json.dumps(cli))
open('push.luau','w',encoding='utf-8').write(lua)
