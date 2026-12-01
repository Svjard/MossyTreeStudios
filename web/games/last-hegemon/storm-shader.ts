import fragmentSource from './intro-storm.frag?raw';

const vertexSource = `
  attribute vec2 position;
  void main() {
    gl_Position = vec4(position, 0.0, 1.0);
  }
`;

export function createStormShader(canvas: HTMLCanvasElement, strikeTime: number) {
  const gl = canvas.getContext('webgl', { alpha: true, depth: false, antialias: false });
  if (!gl) return null;

  const program = gl.createProgram();
  if (!program) return null;
  for (const [type, source] of [[gl.VERTEX_SHADER, vertexSource], [gl.FRAGMENT_SHADER, fragmentSource]] as const) {
    const shader = gl.createShader(type);
    if (!shader) {
      gl.deleteProgram(program);
      return null;
    }
    gl.shaderSource(shader, source);
    gl.compileShader(shader);
    const ready = gl.getShaderParameter(shader, gl.COMPILE_STATUS);
    if (ready) gl.attachShader(program, shader);
    gl.deleteShader(shader);
    if (!ready) {
      gl.deleteProgram(program);
      return null;
    }
  }
  gl.linkProgram(program);
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) {
    gl.deleteProgram(program);
    return null;
  }

  const geometry = gl.createBuffer();
  if (!geometry) {
    gl.deleteProgram(program);
    return null;
  }
  gl.useProgram(program);
  gl.bindBuffer(gl.ARRAY_BUFFER, geometry);
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
  const position = gl.getAttribLocation(program, 'position');
  gl.enableVertexAttribArray(position);
  gl.vertexAttribPointer(position, 2, gl.FLOAT, false, 0, 0);
  const resolution = gl.getUniformLocation(program, 'resolution');
  const time = gl.getUniformLocation(program, 'elapsed');
  gl.uniform1f(gl.getUniformLocation(program, 'strike_time'), strikeTime);

  return {
    draw(elapsed: number): void {
      gl.viewport(0, 0, gl.drawingBufferWidth, gl.drawingBufferHeight);
      gl.uniform2f(resolution, gl.drawingBufferWidth, gl.drawingBufferHeight);
      gl.uniform1f(time, elapsed);
      gl.drawArrays(gl.TRIANGLES, 0, 3);
    },
    dispose(): void {
      gl.deleteBuffer(geometry);
      gl.deleteProgram(program);
    },
  };
}
