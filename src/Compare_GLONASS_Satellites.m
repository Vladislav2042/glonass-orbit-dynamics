clear; clc; close all;

%% ==================== КОНСТАНТЫ ====================
mu = 398600.4418;
RE = 6378.14;
J2 = 1.08263e-3;

%% ==================== ПАРАМЕТРЫ ====================
h0 = 1500;                    % Высота (км) — ИЗМЕНИЛИ
T_total = 30 * 86400;         % 30 суток
tspan = [0, T_total];
options = odeset('RelTol', 1e-8, 'AbsTol', 1e-8);

UT0 = 43200;                  % Начальное UT (полдень)

% Два сценария солнечной активности
scenarios = struct();
scenarios(1).name   = 'Спокойное Солнце';
scenarios(1).f107A  = 70;
scenarios(1).f107D  = 70;
scenarios(1).ap     = 4;

scenarios(2).name   = 'Вспышка (высокая активность)';
scenarios(2).f107A  = 250;
scenarios(2).f107D  = 250;
scenarios(2).ap     = 50;

% Спутники
sats = {'GLONASS-M', 'GLONASS-K', 'GLONASS-K2'};
B    = [0.0155, 0.0235, 0.0159];   % Баллистические коэффициенты

%% ==================== НАЧАЛЬНЫЕ УСЛОВИЯ ====================
r0 = [RE + h0; 0; 0];
v_circ = sqrt(mu / norm(r0));
v0 = [0; v_circ; 0];
y0 = [r0; v0];

%% ==================== РАСЧЁТ ====================
results = struct();

for s = 1:length(scenarios)
    fprintf('\n=== %s ===\n', scenarios(s).name);
    
    for i = 1:3
        fprintf('  %s ... ', sats{i});
        
        % Создаём указатель на функцию плотности с текущими параметрами
        denc_handle = @(h_m, sec) denc_with_params(h_m, sec, scenarios(s));
        
        [t, y] = ode113(@(t,y) orbit_dynamics(t, y, mu, RE, J2, B(i), ...
                           denc_handle, UT0), tspan, y0, options);
        
        r_mag = sqrt(y(:,1).^2 + y(:,2).^2 + y(:,3).^2);
        h = r_mag - RE;
        
        results(s,i).name    = sats{i};
        results(s,i).t       = t;
        results(s,i).h       = h;
        results(s,i).h_final = h(end);
        results(s,i).delta_h = h(end) - h(1);
        results(s,i).B       = B(i);
        
        fprintf('Δh = %.2f км\n', results(s,i).delta_h);
    end
end

%% ==================== ГРАФИКИ ====================
%% ==================== ГРАФИКИ (исправленные) ====================
% Определяем цвета и имена сценариев
scenario_colors = {'b', 'r'};
scenario_names = {scenarios(1).name, scenarios(2).name};

for i = 1:3
    figure;
    hold on;
    for s = 1:2
        plot(results(s,i).t / 86400, results(s,i).h, ...
             'Color', scenario_colors{s}, 'LineWidth', 2);
    end
    xlabel('Время, сутки');
    ylabel('Высота, км');
    title(sprintf('%s (B = %.4f м²/кг)', sats{i}, results(1,i).B));
    legend(scenario_names, 'Location', 'best');
    grid on; box on;
    hold off;
end

sgtitle(sprintf('Деградация орбиты за 30 суток (h_0 = %d км)', h0), 'FontSize', 14);

%% ==================== ВСПОМОГАТЕЛЬНАЯ ФУНКЦИЯ ====================
function [T, rho] = denc_with_params(h_m, seconds, scenario)
    lat = 64.8;
    lon = 0;
    day = 200;
    year = 2026;
    
    [T, rho] = atmosnrlmsise00(h_m, lat, lon, year, day, seconds, ...
                               scenario.f107A, scenario.f107D, scenario.ap);
end